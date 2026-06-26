import Foundation
import Combine

/// User-facing settings, persisted to UserDefaults and surfaced as a PolicyConfig.
final class AppSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var strictEnabled: Bool { didSet { defaults.set(strictEnabled, forKey: K.strict) } }
    @Published var strangerAlwaysEnabled: Bool { didSet { defaults.set(strangerAlwaysEnabled, forKey: K.stranger) } }
    @Published var walkAwayEnabled: Bool { didSet { defaults.set(walkAwayEnabled, forKey: K.walkAway) } }
    @Published var graceSeconds: Double { didSet { defaults.set(graceSeconds, forKey: K.grace) } }
    @Published var walkAwaySeconds: Double { didSet { defaults.set(walkAwaySeconds, forKey: K.walkAwaySecs) } }
    @Published var sensitivity: Double { didSet { defaults.set(sensitivity, forKey: K.sensitivity) } }
    /// Calibrated at enrollment from the owner's own sample spread. Not user-edited.
    @Published var baselineThreshold: Double { didSet { defaults.set(baselineThreshold, forKey: K.baseline) } }
    /// Blink + motion anti-spoof: a held photo of you won't pass as you.
    @Published var livenessEnabled: Bool { didSet { defaults.set(livenessEnabled, forKey: K.liveness) } }
    /// Post a notification when the screen locks.
    @Published var notificationsEnabled: Bool { didSet { defaults.set(notificationsEnabled, forKey: K.notifications) } }

    private enum K {
        static let strict = "strictEnabled"
        static let stranger = "strangerAlwaysEnabled"
        static let walkAway = "walkAwayEnabled"
        static let grace = "graceSeconds"
        static let walkAwaySecs = "walkAwaySeconds"
        static let sensitivity = "sensitivity"
        static let baseline = "baselineThreshold"
        static let liveness = "livenessEnabled"
        static let notifications = "notificationsEnabled"
    }

    init() {
        let d = PolicyConfig.default
        strictEnabled = defaults.object(forKey: K.strict) as? Bool ?? d.strictEnabled
        strangerAlwaysEnabled = defaults.object(forKey: K.stranger) as? Bool ?? d.strangerAlwaysEnabled
        walkAwayEnabled = defaults.object(forKey: K.walkAway) as? Bool ?? d.walkAwayEnabled
        graceSeconds = defaults.object(forKey: K.grace) as? Double ?? d.graceSeconds
        walkAwaySeconds = defaults.object(forKey: K.walkAwaySecs) as? Double ?? d.walkAwaySeconds
        sensitivity = defaults.object(forKey: K.sensitivity) as? Double ?? 0.5
        baselineThreshold = defaults.object(forKey: K.baseline) as? Double ?? 1.0
        livenessEnabled = defaults.object(forKey: K.liveness) as? Bool ?? true
        notificationsEnabled = defaults.object(forKey: K.notifications) as? Bool ?? true
    }

    var policyConfig: PolicyConfig {
        PolicyConfig(strictEnabled: strictEnabled,
                     strangerAlwaysEnabled: strangerAlwaysEnabled,
                     walkAwayEnabled: walkAwayEnabled,
                     graceSeconds: graceSeconds,
                     walkAwaySeconds: walkAwaySeconds)
    }

    /// Effective feature-print distance threshold. The slider scales the
    /// enrollment-calibrated baseline: 0 = lenient (1.8x), 0.5 ≈ 1.15x, 1 = strict (0.5x).
    var matchThreshold: Float {
        let scale = 1.8 - 1.3 * sensitivity
        return Float(baselineThreshold * scale)
    }
}
