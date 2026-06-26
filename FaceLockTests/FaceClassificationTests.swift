import XCTest

final class FaceClassificationTests: XCTestCase {

    func testClassifiesAsOwnerWhenWithinThreshold() {
        let c = FaceClassifier(threshold: 0.5)
        XCTAssertEqual(c.classify(minDistanceToOwner: 0.3), .owner)
    }

    func testClassifiesAsUnknownWhenBeyondThreshold() {
        let c = FaceClassifier(threshold: 0.5)
        XCTAssertEqual(c.classify(minDistanceToOwner: 0.7), .unknown)
    }

    func testAtThresholdIsOwner() {
        let c = FaceClassifier(threshold: 0.5)
        XCTAssertEqual(c.classify(minDistanceToOwner: 0.5), .owner)
    }

    func testNoDistanceIsUnknown() {
        let c = FaceClassifier(threshold: 0.5)
        XCTAssertEqual(c.classify(minDistanceToOwner: nil), .unknown)
    }

    func testFrameResultCountsOwnerAndUnknowns() {
        let c = FaceClassifier(threshold: 0.5)
        let r = c.frameResult(faceDistances: [0.2, 0.9, nil, 0.4])
        XCTAssertTrue(r.ownerPresent)
        XCTAssertEqual(r.unknownCount, 2)
        XCTAssertEqual(r.faceCount, 4)
    }

    func testFrameResultEmptyIsAllZero() {
        let c = FaceClassifier(threshold: 0.5)
        let r = c.frameResult(faceDistances: [])
        XCTAssertFalse(r.ownerPresent)
        XCTAssertEqual(r.unknownCount, 0)
        XCTAssertEqual(r.faceCount, 0)
    }
}
