import Foundation

/// Dead-simple file logger for diagnostics, bypassing unified logging (which is
/// unreliable to capture when the app is launched outside a normal session).
enum DiagLog {
    static let url = URL(fileURLWithPath: "/tmp/facelock-diag.log")

    static func reset() {
        try? Data().write(to: url)
    }

    static func write(_ line: String) {
        guard let data = (line + "\n").data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            handle.seekToEndOfFile()
            handle.write(data)
        } else {
            try? data.write(to: url)
        }
    }
}
