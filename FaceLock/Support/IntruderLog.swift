import Foundation
import os

/// One recorded intruder event (a snapshot saved when a stranger locked the Mac).
struct IntruderEvent: Identifiable {
    let id: String
    let date: Date
    let reason: String
    let imageURL: URL
}

/// Persists intruder snapshots to Application Support and lists them back.
/// Keeps only the most recent `maxKept` events.
enum IntruderLog {
    private static let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "intruder")
    static let maxKept = 50

    private static var directory: URL {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FaceLock/intruders", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Save a JPEG snapshot for a lock event. Filename encodes time + reason.
    static func record(jpeg: Data, reason: String, date: Date) {
        let safeReason = reason.replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let name = "\(Int(date.timeIntervalSince1970))_\(safeReason).jpg"
        let url = directory.appendingPathComponent(name)
        do {
            try jpeg.write(to: url, options: [.atomic])
            logger.info("recorded intruder snapshot \(name)")
            prune()
        } catch {
            logger.error("failed to save intruder snapshot: \(error.localizedDescription)")
        }
    }

    static func events() -> [IntruderEvent] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory,
            includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "jpg" }.compactMap { url in
            let base = url.deletingPathExtension().lastPathComponent
            let parts = base.split(separator: "_", maxSplits: 1)
            guard let epoch = Double(parts.first ?? "") else { return nil }
            let reason = parts.count > 1 ? String(parts[1]).replacingOccurrences(of: "-", with: " ") : "stranger"
            return IntruderEvent(id: base, date: Date(timeIntervalSince1970: epoch),
                                 reason: reason, imageURL: url)
        }
        .sorted { $0.date > $1.date }
    }

    static func clear() {
        for event in events() { try? FileManager.default.removeItem(at: event.imageURL) }
    }

    private static func prune() {
        let all = events()
        guard all.count > maxKept else { return }
        for event in all.dropFirst(maxKept) { try? FileManager.default.removeItem(at: event.imageURL) }
    }
}
