import Foundation

/// One camera frame's worth of classification, produced by FaceMatcher.
struct FrameResult: Equatable {
    /// The enrolled owner's face is present in this frame.
    var ownerPresent: Bool
    /// Number of detected faces classified as NOT the owner.
    var unknownCount: Int
    /// Total faces detected (owner + unknown).
    var faceCount: Int

    init(ownerPresent: Bool, unknownCount: Int, faceCount: Int) {
        self.ownerPresent = ownerPresent
        self.unknownCount = unknownCount
        self.faceCount = faceCount
    }
}

/// Which lock rules are active and their timing. Mirrors user settings.
struct PolicyConfig: Equatable {
    /// Owner absent AND >=1 unknown present. The default rule.
    var strictEnabled: Bool
    /// >=1 unknown present, even if the owner is also in frame (shoulder-surfer).
    var strangerAlwaysEnabled: Bool
    /// Owner absent and nobody present (walk-away auto-lock).
    var walkAwayEnabled: Bool
    /// Seconds a stranger-based condition must hold continuously before locking.
    var graceSeconds: Double
    /// Seconds the walk-away (empty room) condition must hold before locking.
    var walkAwaySeconds: Double

    static let `default` = PolicyConfig(
        strictEnabled: true,
        strangerAlwaysEnabled: false,
        walkAwayEnabled: false,
        graceSeconds: 4,
        walkAwaySeconds: 30
    )
}

/// The rules, identified for status reporting.
enum LockRule: String, Equatable, CaseIterable {
    case strict
    case strangerAlways
    case walkAway
}

/// What the engine is currently doing — drives the menu-bar status.
enum PolicyStatus: Equatable {
    /// Nothing arming: owner present, empty room (walk-away off), or monitoring.
    case clear
    /// A rule's condition is being held; counting toward a lock.
    case arming(rule: LockRule, secondsHeld: Double, threshold: Double)
}

/// Result of feeding one frame to the engine.
struct PolicyOutput: Equatable {
    var shouldLock: Bool
    var status: PolicyStatus
    /// Which rule fired the lock (nil when not locking). Drives intruder snapshots.
    var lockedBy: LockRule? = nil
}
