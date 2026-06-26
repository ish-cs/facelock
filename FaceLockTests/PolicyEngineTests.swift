import XCTest

final class PolicyEngineTests: XCTestCase {

    private func frame(owner: Bool, unknown: Int) -> FrameResult {
        FrameResult(ownerPresent: owner, unknownCount: unknown,
                    faceCount: (owner ? 1 : 0) + unknown)
    }

    // MARK: Strict rule (owner absent AND stranger present)

    func testStrictLocksAfterGraceWhenOwnerAbsentAndStrangerPresent() {
        let engine = PolicyEngine(config: .default) // strict on, grace 4
        let stranger = frame(owner: false, unknown: 1)
        XCTAssertFalse(engine.evaluate(stranger, at: 0).shouldLock)   // start arming
        XCTAssertFalse(engine.evaluate(stranger, at: 3.9).shouldLock) // under grace
        XCTAssertTrue(engine.evaluate(stranger, at: 4.0).shouldLock)  // grace reached -> lock
    }

    func testStrictDoesNotLockBeforeGraceAndReportsArming() {
        let engine = PolicyEngine(config: .default)
        let stranger = frame(owner: false, unknown: 1)
        XCTAssertFalse(engine.evaluate(stranger, at: 0).shouldLock)
        let out = engine.evaluate(stranger, at: 2.0)
        XCTAssertFalse(out.shouldLock)
        XCTAssertEqual(out.status, .arming(rule: .strict, secondsHeld: 2.0, threshold: 4))
    }

    func testFlickerResetsGraceTimer() {
        let engine = PolicyEngine(config: .default)
        let stranger = frame(owner: false, unknown: 1)
        let ownerBack = frame(owner: true, unknown: 1) // owner reappears -> strict inactive
        XCTAssertFalse(engine.evaluate(stranger, at: 0).shouldLock)
        XCTAssertFalse(engine.evaluate(stranger, at: 3.0).shouldLock)
        XCTAssertFalse(engine.evaluate(ownerBack, at: 3.5).shouldLock) // resets timer
        XCTAssertFalse(engine.evaluate(stranger, at: 6.0).shouldLock)  // restart, 0 held
        XCTAssertTrue(engine.evaluate(stranger, at: 10.0).shouldLock)  // 10-6=4 -> lock
    }

    func testStrictDisabledNeverLocks() {
        let cfg = PolicyConfig(strictEnabled: false, strangerAlwaysEnabled: false,
                               walkAwayEnabled: false, graceSeconds: 4, walkAwaySeconds: 30)
        let engine = PolicyEngine(config: cfg)
        let stranger = frame(owner: false, unknown: 1)
        XCTAssertFalse(engine.evaluate(stranger, at: 0).shouldLock)
        XCTAssertFalse(engine.evaluate(stranger, at: 100).shouldLock)
    }

    func testStrictIgnoresStrangerWhenOwnerPresent() {
        let engine = PolicyEngine(config: .default) // strict only
        let both = frame(owner: true, unknown: 1)
        XCTAssertFalse(engine.evaluate(both, at: 0).shouldLock)
        let out = engine.evaluate(both, at: 100)
        XCTAssertFalse(out.shouldLock)
        XCTAssertEqual(out.status, .clear)
    }

    // MARK: Stranger-always rule

    func testStrangerAlwaysLocksEvenWithOwnerPresent() {
        let cfg = PolicyConfig(strictEnabled: false, strangerAlwaysEnabled: true,
                               walkAwayEnabled: false, graceSeconds: 4, walkAwaySeconds: 30)
        let engine = PolicyEngine(config: cfg)
        let both = frame(owner: true, unknown: 1)
        XCTAssertFalse(engine.evaluate(both, at: 0).shouldLock)
        XCTAssertTrue(engine.evaluate(both, at: 4.0).shouldLock)
    }

    // MARK: Walk-away rule (uses its own timeout, not grace)

    func testWalkAwayLocksAfterItsOwnTimeoutNotGrace() {
        let cfg = PolicyConfig(strictEnabled: false, strangerAlwaysEnabled: false,
                               walkAwayEnabled: true, graceSeconds: 4, walkAwaySeconds: 30)
        let engine = PolicyEngine(config: cfg)
        let empty = frame(owner: false, unknown: 0)
        XCTAssertFalse(engine.evaluate(empty, at: 0).shouldLock)
        XCTAssertFalse(engine.evaluate(empty, at: 4.0).shouldLock)  // grace passed, walkaway still arming
        XCTAssertFalse(engine.evaluate(empty, at: 29.9).shouldLock)
        XCTAssertTrue(engine.evaluate(empty, at: 30.0).shouldLock)
    }

    func testEmptyRoomWithWalkAwayOffStaysClear() {
        let engine = PolicyEngine(config: .default) // walkaway off
        let empty = frame(owner: false, unknown: 0)
        let out = engine.evaluate(empty, at: 100)
        XCTAssertFalse(out.shouldLock)
        XCTAssertEqual(out.status, .clear)
    }

    // MARK: post-lock behavior

    func testTimerResetsAfterLockToAvoidSpam() {
        let engine = PolicyEngine(config: .default) // grace 4
        let stranger = frame(owner: false, unknown: 1)
        _ = engine.evaluate(stranger, at: 0)
        XCTAssertTrue(engine.evaluate(stranger, at: 4.0).shouldLock)  // locks
        XCTAssertFalse(engine.evaluate(stranger, at: 4.1).shouldLock) // reset, re-arming
        XCTAssertTrue(engine.evaluate(stranger, at: 8.1).shouldLock)  // 8.1-4.1=4 -> lock again
    }
}
