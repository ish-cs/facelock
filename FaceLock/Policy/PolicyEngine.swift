import Foundation

/// Pure decision engine: turns a stream of per-frame results into lock decisions.
///
/// Deterministic and time-injected (`now` passed in) so it can be unit-tested
/// without real clocks. Holds no system dependencies.
final class PolicyEngine {
    private var config: PolicyConfig
    /// Timestamp a rule's condition first became continuously active; nil when inactive.
    private var activeSince: [LockRule: Double] = [:]

    init(config: PolicyConfig = .default) {
        self.config = config
    }

    func update(config: PolicyConfig) {
        self.config = config
    }

    /// Clear all arming timers (e.g. after a snooze) so nothing fires immediately.
    func reset() {
        activeSince.removeAll()
    }

    /// Feed one frame. `now` is a monotonic timestamp in seconds.
    func evaluate(_ result: FrameResult, at now: Double) -> PolicyOutput {
        // Each rule's condition for THIS frame, gated by whether it's enabled.
        let conditions: [LockRule: Bool] = [
            .strict: config.strictEnabled && !result.ownerPresent && result.unknownCount >= 1,
            .strangerAlways: config.strangerAlwaysEnabled && result.unknownCount >= 1,
            .walkAway: config.walkAwayEnabled && !result.ownerPresent && result.unknownCount == 0,
        ]
        // Stranger-based rules share the grace slider; walk-away has its own delay.
        let thresholds: [LockRule: Double] = [
            .strict: config.graceSeconds,
            .strangerAlways: config.graceSeconds,
            .walkAway: config.walkAwaySeconds,
        ]

        var shouldLock = false
        var firingRule: LockRule?
        var bestArming: (rule: LockRule, held: Double, threshold: Double)?

        for rule in LockRule.allCases {
            guard conditions[rule] == true else {
                activeSince[rule] = nil // condition broke -> reset this rule's timer
                continue
            }
            let since = activeSince[rule] ?? now
            activeSince[rule] = since
            let held = now - since
            let threshold = thresholds[rule] ?? config.graceSeconds
            if held >= threshold {
                shouldLock = true
                if firingRule == nil { firingRule = rule }
            } else if bestArming == nil || held > bestArming!.held {
                bestArming = (rule, held, threshold) // report the rule closest to firing
            }
        }

        if shouldLock {
            activeSince.removeAll() // reset everything so we don't spam locks
            return PolicyOutput(shouldLock: true, status: .clear, lockedBy: firingRule)
        }
        if let a = bestArming {
            return PolicyOutput(shouldLock: false,
                                status: .arming(rule: a.rule, secondsHeld: a.held, threshold: a.threshold))
        }
        return PolicyOutput(shouldLock: false, status: .clear)
    }
}
