import XCTest
import CoreGraphics

final class ROIGeometryTests: XCTestCase {

    func testFullyInsideIsUnchanged() {
        let r = CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        XCTAssertEqual(clampedToUnitSquare(r), r)
    }

    func testNegativeYOriginIsClampedToZero() {
        // The real failing box shape: origin below the frame's bottom edge.
        let r = CGRect(x: 0.25, y: -0.25, width: 0.5, height: 0.75)
        XCTAssertEqual(clampedToUnitSquare(r), CGRect(x: 0.25, y: 0, width: 0.5, height: 0.5))
    }

    func testOverflowingRightEdgeIsClampedToWidth() {
        let r = CGRect(x: 0.75, y: 0.25, width: 0.5, height: 0.25)
        XCTAssertEqual(clampedToUnitSquare(r), CGRect(x: 0.75, y: 0.25, width: 0.25, height: 0.25))
    }

    func testFullyOutsideReturnsNil() {
        XCTAssertNil(clampedToUnitSquare(CGRect(x: 1.5, y: 1.5, width: 0.25, height: 0.25)))
    }
}
