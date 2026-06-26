import XCTest
import CoreGraphics

final class LivenessTests: XCTestCase {

    // MARK: eyeOpenness

    func testOpenEyeHasHigherOpennessThanClosed() {
        // open eye: noticeable vertical spread
        let open = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 0.5, y: 0.4), CGPoint(x: 0.5, y: -0.4)]
        // closed eye: nearly flat
        let closed = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 0.5, y: 0.02), CGPoint(x: 0.5, y: -0.02)]
        XCTAssertGreaterThan(eyeOpenness(open), eyeOpenness(closed))
    }

    func testClosedEyeOpennessIsSmall() {
        let closed = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 0.5, y: 0.02), CGPoint(x: 0.5, y: -0.02)]
        XCTAssertLessThan(eyeOpenness(closed), 0.18)
    }

    // MARK: BlinkDetector

    func testBlinkRegistersOnReopen() {
        let b = BlinkDetector()
        XCTAssertFalse(b.update(openness: 0.30)) // open
        XCTAssertFalse(b.update(openness: 0.10)) // closed
        XCTAssertTrue(b.update(openness: 0.30))  // reopened -> blink
    }

    func testNoBlinkWhenEyesStayOpen() {
        let b = BlinkDetector()
        XCTAssertFalse(b.update(openness: 0.30))
        XCTAssertFalse(b.update(openness: 0.35))
    }

    // MARK: LivenessDetector

    func testStartsLive() {
        XCTAssertTrue(LivenessDetector().update(motion: false, blink: false))
    }

    func testBecomesNotLiveAfterStaticLimit() {
        let d = LivenessDetector()
        d.staticLimit = 3
        XCTAssertTrue(d.update(motion: false, blink: false))  // 1
        XCTAssertTrue(d.update(motion: false, blink: false))  // 2
        XCTAssertFalse(d.update(motion: false, blink: false)) // 3 -> not live
    }

    func testMotionKeepsLive() {
        let d = LivenessDetector()
        d.staticLimit = 2
        _ = d.update(motion: false, blink: false)
        XCTAssertTrue(d.update(motion: true, blink: false)) // resets
        XCTAssertTrue(d.update(motion: false, blink: false))
    }

    func testBlinkKeepsLive() {
        let d = LivenessDetector()
        d.staticLimit = 2
        _ = d.update(motion: false, blink: false)
        XCTAssertTrue(d.update(motion: false, blink: true)) // resets
    }
}
