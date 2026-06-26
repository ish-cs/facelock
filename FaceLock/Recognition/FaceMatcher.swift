import Vision
import CoreVideo
import ImageIO
import os

/// One frame's matched result: the policy input plus the closest-to-owner
/// distance (surfaced in the menu so the sensitivity slider can be calibrated).
struct MatchOutcome {
    let frame: FrameResult
    let minOwnerDistance: Float?
}

/// Detects faces in a frame and classifies each as owner vs unknown using
/// Vision image feature-prints. Swappable: upstream only consumes `process`.
final class FaceMatcher {
    private let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "matcher")
    private let profile: FaceProfile
    private var classifier: FaceClassifier
    private let orientation: CGImagePropertyOrientation

    init(profile: FaceProfile, threshold: Float, orientation: CGImagePropertyOrientation = .up) {
        self.profile = profile
        self.classifier = FaceClassifier(threshold: threshold)
        self.orientation = orientation
    }

    func updateThreshold(_ t: Float) { classifier.threshold = t }

    /// Classify every face in the frame.
    func process(_ pixelBuffer: CVPixelBuffer) -> MatchOutcome {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: orientation, options: [:])
        let detect = VNDetectFaceRectanglesRequest()
        do {
            try handler.perform([detect])
        } catch {
            logger.error("face detection failed: \(error.localizedDescription)")
            return MatchOutcome(frame: FrameResult(ownerPresent: false, unknownCount: 0, faceCount: 0),
                                minOwnerDistance: nil)
        }
        let faces = detect.results ?? []
        guard !faces.isEmpty else {
            return MatchOutcome(frame: FrameResult(ownerPresent: false, unknownCount: 0, faceCount: 0),
                                minOwnerDistance: nil)
        }

        var distances: [Float?] = []
        for face in faces {
            // Vision face boxes can extend past the frame edge; an out-of-bounds
            // ROI makes the feature-print request throw, dropping the owner to
            // "unknown". Clamp to the unit square first.
            guard let roi = clampedToUnitSquare(face.boundingBox) else {
                distances.append(nil)
                continue
            }
            let fp = VNGenerateImageFeaturePrintRequest()
            fp.regionOfInterest = roi
            do {
                try handler.perform([fp])
                if let obs = fp.results?.first as? VNFeaturePrintObservation {
                    distances.append(profile.minDistance(to: obs))
                } else {
                    distances.append(nil)
                }
            } catch {
                logger.error("feature print failed: \(error.localizedDescription)")
                distances.append(nil)
            }
        }
        let frame = classifier.frameResult(faceDistances: distances)
        return MatchOutcome(frame: frame, minOwnerDistance: distances.compactMap { $0 }.min())
    }

    /// Feature-print of the single largest face, used during enrollment.
    func featurePrintOfLargestFace(_ pixelBuffer: CVPixelBuffer) -> VNFeaturePrintObservation? {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: orientation, options: [:])
        let detect = VNDetectFaceRectanglesRequest()
        guard (try? handler.perform([detect])) != nil,
              let faces = detect.results, !faces.isEmpty,
              let largest = faces.max(by: { area($0.boundingBox) < area($1.boundingBox) })
        else { return nil }

        guard let roi = clampedToUnitSquare(largest.boundingBox) else { return nil }
        let fp = VNGenerateImageFeaturePrintRequest()
        fp.regionOfInterest = roi
        guard (try? handler.perform([fp])) != nil,
              let obs = fp.results?.first as? VNFeaturePrintObservation else { return nil }
        return obs
    }

    private func area(_ r: CGRect) -> CGFloat { r.width * r.height }
}
