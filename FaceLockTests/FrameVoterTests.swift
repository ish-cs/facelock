import XCTest

final class FrameVoterTests: XCTestCase {

    private func f(owner: Bool, unknown: Int) -> FrameResult {
        FrameResult(ownerPresent: owner, unknownCount: unknown, faceCount: (owner ? 1 : 0) + unknown)
    }

    func testSingleStrangerFrameDoesNotCount() {
        let v = FrameVoter(window: 5, strangerMinFrames: 3)
        let out = v.vote(f(owner: false, unknown: 1))
        XCTAssertEqual(out.unknownCount, 0) // needs 3 frames
    }

    func testStrangerCountsAfterEnoughFrames() {
        let v = FrameVoter(window: 5, strangerMinFrames: 3)
        _ = v.vote(f(owner: false, unknown: 1))
        _ = v.vote(f(owner: false, unknown: 1))
        let out = v.vote(f(owner: false, unknown: 1))
        XCTAssertEqual(out.unknownCount, 1)
    }

    func testOwnerStaysPresentThroughBriefDropout() {
        let v = FrameVoter(window: 5, strangerMinFrames: 3)
        _ = v.vote(f(owner: true, unknown: 0))
        // owner missing for a couple frames but still within window
        let out = v.vote(f(owner: false, unknown: 0))
        XCTAssertTrue(out.ownerPresent)
    }

    func testOwnerAbsentAfterWindowExpires() {
        let v = FrameVoter(window: 3, strangerMinFrames: 2)
        _ = v.vote(f(owner: true, unknown: 0))
        _ = v.vote(f(owner: false, unknown: 0))
        _ = v.vote(f(owner: false, unknown: 0))
        let out = v.vote(f(owner: false, unknown: 0)) // owner frame now pushed out
        XCTAssertFalse(out.ownerPresent)
    }
}
