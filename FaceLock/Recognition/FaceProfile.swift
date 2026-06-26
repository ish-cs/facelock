import Vision
import Foundation
import os

/// Persisted enrolled owner face-prints plus nearest-distance lookups.
/// Stores only Vision feature-prints (never raw images), on-device.
final class FaceProfile {
    private let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "profile")
    private(set) var prints: [VNFeaturePrintObservation] = []
    private let fileURL: URL

    init() {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FaceLock", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.fileURL = base.appendingPathComponent("owner.profile")
        load()
    }

    var isEnrolled: Bool { !prints.isEmpty }
    var sampleCount: Int { prints.count }

    /// Smallest distance from `obs` to any enrolled owner sample; nil if not enrolled.
    func minDistance(to obs: VNFeaturePrintObservation) -> Float? {
        guard !prints.isEmpty else { return nil }
        var best = Float.greatestFiniteMagnitude
        var firstErr: String?
        for p in prints {
            var d: Float = 0
            do { try p.computeDistance(&d, to: obs); best = min(best, d) }
            catch { if firstErr == nil { firstErr = "\(error)" } }
        }
        if best == .greatestFiniteMagnitude {
            DiagLog.write("  minDistance: all \(prints.count) computeDistance failed; enrolledCount=\(prints[0].elementCount) enrolledType=\(prints[0].elementType.rawValue) liveCount=\(obs.elementCount) liveType=\(obs.elementType.rawValue) err=\(firstErr ?? "?")")
            return nil
        }
        return best
    }

    func replaceAll(with newPrints: [VNFeaturePrintObservation]) {
        prints = newPrints
        save()
    }

    func clear() {
        prints = []
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func save() {
        do {
            let data = try NSKeyedArchiver.archivedData(withRootObject: prints,
                                                        requiringSecureCoding: true)
            try data.write(to: fileURL, options: [.atomic])
            logger.info("saved \(self.prints.count) face prints")
        } catch {
            logger.error("failed to save profile: \(error.localizedDescription)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            let classes: [AnyClass] = [NSArray.self, VNFeaturePrintObservation.self]
            if let arr = try NSKeyedUnarchiver.unarchivedObject(ofClasses: classes, from: data)
                as? [VNFeaturePrintObservation] {
                prints = arr
                logger.info("loaded \(self.prints.count) face prints")
            }
        } catch {
            logger.error("failed to load profile: \(error.localizedDescription)")
        }
    }
}
