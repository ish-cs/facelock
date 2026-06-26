import Vision
import CoreVideo
import CoreImage
import ImageIO
import os

/// One frame's matched result: the policy input, the closest-to-owner distance
/// (shown in the menu for tuning), and an optional JPEG snapshot when a stranger
/// is present (saved to the intruder log if a lock fires).
struct MatchOutcome {
    let frame: FrameResult
    let minOwnerDistance: Float?
    let snapshotJPEG: Data?
}

/// Detects faces, classifies each as owner vs unknown via Vision feature-prints,
/// and applies a blink + motion liveness gate so a held photo of the owner can't
/// pass as the owner. Swappable: upstream only consumes `process`.
final class FaceMatcher {
    private let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "matcher")
    private let profile: FaceProfile
    private var classifier: FaceClassifier
    private let orientation: CGImagePropertyOrientation
    private let ciContext = CIContext(options: nil)

    // Liveness state (single owner assumed).
    var livenessEnabled = true
    private let blink = BlinkDetector()
    private let liveness = LivenessDetector()
    private var lastOwnerSignature: [UInt8]?
    private let motionThreshold = 6.0

    init(profile: FaceProfile, threshold: Float, orientation: CGImagePropertyOrientation = .up) {
        self.profile = profile
        self.classifier = FaceClassifier(threshold: threshold)
        self.orientation = orientation
    }

    func updateThreshold(_ t: Float) { classifier.threshold = t }

    /// Classify every face in the frame, applying liveness to the owner.
    func process(_ pixelBuffer: CVPixelBuffer) -> MatchOutcome {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: orientation, options: [:])
        let detect = VNDetectFaceLandmarksRequest()
        do {
            try handler.perform([detect])
        } catch {
            logger.error("face detection failed: \(error.localizedDescription)")
            resetLiveness()
            return MatchOutcome(frame: FrameResult(ownerPresent: false, unknownCount: 0, faceCount: 0),
                                minOwnerDistance: nil, snapshotJPEG: nil)
        }
        let faces = detect.results ?? []
        guard !faces.isEmpty else {
            resetLiveness()
            return MatchOutcome(frame: FrameResult(ownerPresent: false, unknownCount: 0, faceCount: 0),
                                minOwnerDistance: nil, snapshotJPEG: nil)
        }

        // Feature-print distance for each face.
        var distances: [Float?] = []
        for face in faces {
            distances.append(distance(for: face, in: pixelBuffer, handler: handler))
        }

        // Pick the best owner-matched face (smallest distance under threshold).
        var ownerIdx: Int?
        var ownerBest = Float.greatestFiniteMagnitude
        for (i, d) in distances.enumerated() where classifier.classify(minDistanceToOwner: d) == .owner {
            if let d, d < ownerBest { ownerBest = d; ownerIdx = i }
        }

        // Liveness gate on the owner face.
        var ownerIsLive = true
        if let idx = ownerIdx {
            ownerIsLive = updateLiveness(for: faces[idx], in: pixelBuffer)
        } else {
            resetLiveness()
        }

        // Tally owner / unknown, demoting a spoofed (non-live) owner to unknown.
        var ownerPresent = false
        var unknownCount = 0
        for (i, d) in distances.enumerated() {
            let isOwner = (i == ownerIdx)
            if isOwner && (!livenessEnabled || ownerIsLive) {
                ownerPresent = true
            } else if isOwner {
                unknownCount += 1 // owner failed liveness -> treat as stranger
            } else if classifier.classify(minDistanceToOwner: d) == .unknown {
                unknownCount += 1
            }
        }

        let frame = FrameResult(ownerPresent: ownerPresent, unknownCount: unknownCount, faceCount: faces.count)
        let snapshot = unknownCount > 0 ? encodeSnapshot(pixelBuffer) : nil
        return MatchOutcome(frame: frame,
                            minOwnerDistance: distances.compactMap { $0 }.min(),
                            snapshotJPEG: snapshot)
    }

    /// Feature-print of the single largest face, used during enrollment.
    func featurePrintOfLargestFace(_ pixelBuffer: CVPixelBuffer) -> VNFeaturePrintObservation? {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: orientation, options: [:])
        let detect = VNDetectFaceRectanglesRequest()
        guard (try? handler.perform([detect])) != nil,
              let faces = detect.results, !faces.isEmpty,
              let largest = faces.max(by: { area($0.boundingBox) < area($1.boundingBox) }),
              let roi = clampedToUnitSquare(largest.boundingBox) else { return nil }

        let fp = VNGenerateImageFeaturePrintRequest()
        fp.regionOfInterest = roi
        guard (try? handler.perform([fp])) != nil,
              let obs = fp.results?.first as? VNFeaturePrintObservation else { return nil }
        return obs
    }

    // MARK: feature print

    private func distance(for face: VNFaceObservation, in buffer: CVPixelBuffer,
                          handler: VNImageRequestHandler) -> Float? {
        guard let roi = clampedToUnitSquare(face.boundingBox) else { return nil }
        let fp = VNGenerateImageFeaturePrintRequest()
        fp.regionOfInterest = roi
        do {
            try handler.perform([fp])
            guard let obs = fp.results?.first as? VNFeaturePrintObservation else { return nil }
            return profile.minDistance(to: obs)
        } catch {
            logger.error("feature print failed: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: liveness

    private func updateLiveness(for face: VNFaceObservation, in buffer: CVPixelBuffer) -> Bool {
        // Blink from eye landmarks.
        var blinked = false
        if let openness = eyeOpennessForFace(face) {
            blinked = blink.update(openness: openness)
        }
        // Motion from the face crop versus the previous frame.
        var moved = false
        if let roi = clampedToUnitSquare(face.boundingBox), let sig = signature(buffer, roi: roi) {
            if let prev = lastOwnerSignature {
                moved = meanAbsDiff(prev, sig) > motionThreshold
            }
            lastOwnerSignature = sig
        }
        return liveness.update(motion: moved, blink: blinked)
    }

    private func resetLiveness() {
        blink.reset()
        liveness.reset()
        lastOwnerSignature = nil
    }

    private func eyeOpennessForFace(_ face: VNFaceObservation) -> CGFloat? {
        guard let lm = face.landmarks else { return nil }
        var values: [CGFloat] = []
        if let l = lm.leftEye { values.append(eyeOpenness(l.normalizedPoints)) }
        if let r = lm.rightEye { values.append(eyeOpenness(r.normalizedPoints)) }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / CGFloat(values.count)
    }

    // MARK: imaging helpers

    /// A tiny 16x16 RGBA signature of the face crop, for frame-to-frame motion.
    private func signature(_ buffer: CVPixelBuffer, roi: CGRect) -> [UInt8]? {
        let ci = CIImage(cvPixelBuffer: buffer)
        let ext = ci.extent
        let rect = CGRect(x: roi.minX * ext.width, y: roi.minY * ext.height,
                          width: roi.width * ext.width, height: roi.height * ext.height)
        guard rect.width > 1, rect.height > 1 else { return nil }
        let scaled = ci.cropped(to: rect)
            .transformed(by: CGAffineTransform(translationX: -rect.minX, y: -rect.minY))
            .transformed(by: CGAffineTransform(scaleX: 16 / rect.width, y: 16 / rect.height))
        var bytes = [UInt8](repeating: 0, count: 16 * 16 * 4)
        ciContext.render(scaled, toBitmap: &bytes, rowBytes: 16 * 4,
                         bounds: CGRect(x: 0, y: 0, width: 16, height: 16),
                         format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        return bytes
    }

    private func meanAbsDiff(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var sum = 0
        for i in a.indices { sum += abs(Int(a[i]) - Int(b[i])) }
        return Double(sum) / Double(a.count)
    }

    private func encodeSnapshot(_ buffer: CVPixelBuffer) -> Data? {
        let ci = CIImage(cvPixelBuffer: buffer)
        let scale = min(1, 480 / ci.extent.width)
        let scaled = ci.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return ciContext.jpegRepresentation(of: scaled,
                                            colorSpace: CGColorSpaceCreateDeviceRGB(),
                                            options: [:])
    }

    private func area(_ r: CGRect) -> CGFloat { r.width * r.height }
}
