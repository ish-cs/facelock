import Foundation

/// Smooths per-frame results over a sliding window so a single noisy frame
/// can't trigger a lock, and a brief owner drop-out doesn't read as "away".
///
/// - Owner is reported present if seen in ANY of the last `window` frames
///   (lenient hysteresis — protects the owner from flicker).
/// - A stranger is only reported if present in at least `strangerMinFrames`
///   of the window (strict — resists false triggers and momentary glitches).
final class FrameVoter {
    let window: Int
    let strangerMinFrames: Int
    private var buffer: [FrameResult] = []

    init(window: Int = 5, strangerMinFrames: Int = 3) {
        self.window = window
        self.strangerMinFrames = strangerMinFrames
    }

    func reset() { buffer.removeAll() }

    /// Add the newest frame and return the smoothed result.
    func vote(_ frame: FrameResult) -> FrameResult {
        buffer.append(frame)
        if buffer.count > window { buffer.removeFirst() }

        let ownerPresent = buffer.contains { $0.ownerPresent }
        let strangerFrames = buffer.filter { $0.unknownCount > 0 }.count
        let unknownCount = strangerFrames >= strangerMinFrames
            ? (buffer.map(\.unknownCount).max() ?? 0)
            : 0
        return FrameResult(ownerPresent: ownerPresent, unknownCount: unknownCount, faceCount: frame.faceCount)
    }
}
