import XCTest
@testable import Znymok

@MainActor
final class RegionCaptureTests: XCTestCase {

    func test_newSession_hasNoCurrentRegion() {
        let session = RegionCaptureSession()
        XCTAssertNil(session.currentRegion)
    }

    func test_startDrag_setsCurrentRegion() {
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 10, y: 20))
        XCTAssertNotNil(session.currentRegion)
    }

    func test_updateDrag_updatesRegionFromStartPoint() {
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 10, y: 10))
        session.updateDrag(to: CGPoint(x: 50, y: 60))
        XCTAssertEqual(session.currentRegion, CGRect(x: 10, y: 10, width: 40, height: 50))
    }

    func test_updateDrag_normalizesReverseDirection() {
        // Dragging up-left produces a correctly normalized rect
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 100, y: 100))
        session.updateDrag(to: CGPoint(x: 50, y: 60))
        XCTAssertEqual(session.currentRegion, CGRect(x: 50, y: 60, width: 50, height: 40))
    }

    func test_endDrag_withValidRegion_returnsSuccess() {
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        let result = session.endDrag(at: CGPoint(x: 100, y: 100))
        XCTAssertEqual(result, .success(region: CGRect(x: 0, y: 0, width: 100, height: 100)))
    }

    func test_endDrag_withExactly6x6_returnsSuccess() {
        // 6x6 is exactly at the minimum — must succeed
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        let result = session.endDrag(at: CGPoint(x: 6, y: 6))
        XCTAssertEqual(result, .success(region: CGRect(x: 0, y: 0, width: 6, height: 6)))
    }

    func test_endDrag_withTooNarrowRegion_returnsCancelled() {
        // 5x100 is too narrow — silent cancel
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        let result = session.endDrag(at: CGPoint(x: 5, y: 100))
        XCTAssertEqual(result, .cancelled)
    }

    func test_endDrag_withTooShortRegion_returnsCancelled() {
        // 100x5 is too short — silent cancel
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        let result = session.endDrag(at: CGPoint(x: 100, y: 5))
        XCTAssertEqual(result, .cancelled)
    }

    func test_endDrag_withJustUnder6pxWidth_returnsCancelled() {
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        let result = session.endDrag(at: CGPoint(x: 5.9, y: 100))
        XCTAssertEqual(result, .cancelled)
    }

    func test_endDrag_withoutStartDrag_returnsCancelled() {
        let session = RegionCaptureSession()
        let result = session.endDrag(at: CGPoint(x: 100, y: 100))
        XCTAssertEqual(result, .cancelled)
    }

    func test_endDrag_clearsCurrentRegion() {
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        _ = session.endDrag(at: CGPoint(x: 100, y: 100))
        XCTAssertNil(session.currentRegion)
    }

    func test_cancel_returnsCancelled() {
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        let result = session.cancel()
        XCTAssertEqual(result, .cancelled)
    }

    func test_cancel_clearsCurrentRegion() {
        let session = RegionCaptureSession()
        session.startDrag(at: CGPoint(x: 0, y: 0))
        _ = session.cancel()
        XCTAssertNil(session.currentRegion)
    }

    func test_cancelWithoutDrag_returnsCancelled() {
        let session = RegionCaptureSession()
        let result = session.cancel()
        XCTAssertEqual(result, .cancelled)
    }
}
