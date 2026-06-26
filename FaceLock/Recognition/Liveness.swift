import CoreGraphics

/// Vertical-to-horizontal ratio of a set of eye landmark points. Drops toward
/// zero when the eye closes (points collapse vertically), used to detect blinks.
func eyeOpenness(_ points: [CGPoint]) -> CGFloat {
    guard points.count >= 2 else { return 1 }
    let xs = points.map(\.x), ys = points.map(\.y)
    let w = (xs.max() ?? 0) - (xs.min() ?? 0)
    let h = (ys.max() ?? 0) - (ys.min() ?? 0)
    return w > 0 ? h / w : 1
}

/// Detects a completed blink: openness must dip below `closeThreshold` and then
/// recover above `openThreshold`.
final class BlinkDetector {
    var closeThreshold: CGFloat = 0.18
    var openThreshold: CGFloat = 0.25
    private var wasClosed = false

    /// Feed one frame's openness; returns true exactly on the frame a blink completes.
    func update(openness: CGFloat) -> Bool {
        if openness < closeThreshold {
            wasClosed = true
            return false
        }
        if openness > openThreshold && wasClosed {
            wasClosed = false
            return true
        }
        return false
    }

    func reset() { wasClosed = false }
}

/// Anti-spoof gate. A live person blinks or micro-moves; a held photo doesn't.
/// We only demote a recognized owner to "not live" after `staticLimit`
/// consecutive frames with NO motion AND NO blink — so a real owner (who moves
/// within a second or two) is never demoted, but a static photo eventually is.
final class LivenessDetector {
    var staticLimit: Int = 12
    private(set) var staticFrames = 0

    /// Returns whether the owner currently counts as live.
    func update(motion: Bool, blink: Bool) -> Bool {
        if motion || blink {
            staticFrames = 0
        } else {
            staticFrames += 1
        }
        return staticFrames < staticLimit
    }

    func reset() { staticFrames = 0 }
}
