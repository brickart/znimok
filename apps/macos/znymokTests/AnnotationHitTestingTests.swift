import XCTest
import CoreGraphics

/// Unit tests for the `Annotation` model and `AnnotationHitTesting` (ADR 0007): Stacking Order,
/// topmost-hit selection, resize-handle positions, and the corner/edge resize math — all in pure
/// image-pixel space, no app launch.
final class AnnotationHitTestingTests: XCTestCase {

    // MARK: - Stacking Order & topmost hit

    func testTopmostPicksTheNewestAnnotationWhenTheyOverlap() {
        let bottom = rectangle(CGRect(x: 0, y: 0, width: 100, height: 100))
        let top = rectangle(CGRect(x: 50, y: 50, width: 100, height: 100))
        // Back-to-front: `top` is appended last, so it sits on top (newest on top).
        let annotations = [bottom, top]

        let hit = AnnotationHitTesting.topmost(in: annotations, at: CGPoint(x: 75, y: 75))

        XCTAssertEqual(hit, top.id)
    }

    func testTopmostReturnsNilOnEmptyCanvas() {
        let annotations = [rectangle(CGRect(x: 0, y: 0, width: 10, height: 10))]

        XCTAssertNil(AnnotationHitTesting.topmost(in: annotations, at: CGPoint(x: 500, y: 500)))
    }

    func testTopmostPicksTheOnlyAnnotationContainingThePoint() {
        let left = rectangle(CGRect(x: 0, y: 0, width: 40, height: 40))
        let right = rectangle(CGRect(x: 100, y: 0, width: 40, height: 40))

        let hit = AnnotationHitTesting.topmost(in: [left, right], at: CGPoint(x: 110, y: 20))

        XCTAssertEqual(hit, right.id)
    }

    // MARK: - Handle geometry

    func testCornerAndEdgeHandlesSitOnTheBoundingBox() {
        let rect = CGRect(x: 10, y: 20, width: 100, height: 60)

        XCTAssertEqual(ResizeHandle.topLeft.position(in: rect), CGPoint(x: 10, y: 20))
        XCTAssertEqual(ResizeHandle.bottomRight.position(in: rect), CGPoint(x: 110, y: 80))
        XCTAssertEqual(ResizeHandle.top.position(in: rect), CGPoint(x: 60, y: 20))
        XCTAssertEqual(ResizeHandle.right.position(in: rect), CGPoint(x: 110, y: 50))
    }

    func testHandleHitTestFindsTheGrabbedCornerWithinRadius() {
        let annotation = rectangle(CGRect(x: 0, y: 0, width: 100, height: 100))

        let handle = AnnotationHitTesting.handle(of: annotation,
                                                 at: CGPoint(x: 103, y: 98),
                                                 radius: 6)

        XCTAssertEqual(handle, .bottomRight)
    }

    func testHandleHitTestPrefersACornerOverANearbyEdge() {
        let annotation = rectangle(CGRect(x: 0, y: 0, width: 100, height: 100))

        // Near the top-right corner; a large radius also catches the `top`/`right` edges — the corner
        // must win.
        let handle = AnnotationHitTesting.handle(of: annotation,
                                                 at: CGPoint(x: 100, y: 0),
                                                 radius: 60)

        XCTAssertEqual(handle, .topRight)
    }

    func testHandleHitTestMissesWhenPointerIsFarFromEveryHandle() {
        let annotation = rectangle(CGRect(x: 0, y: 0, width: 100, height: 100))

        XCTAssertNil(AnnotationHitTesting.handle(of: annotation,
                                                 at: CGPoint(x: 50, y: 50),
                                                 radius: 6))
    }

    // MARK: - Resize math

    func testCornerResizeRedrawsFromTheOppositeCorner() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

        let resized = ResizeHandle.bottomRight.resizing(rect, to: CGPoint(x: 150, y: 130))

        XCTAssertEqual(resized, CGRect(x: 0, y: 0, width: 150, height: 130))
    }

    func testEdgeResizeMovesOnlyItsOwnEdge() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

        let resized = ResizeHandle.right.resizing(rect, to: CGPoint(x: 140, y: 999))

        XCTAssertEqual(resized, CGRect(x: 0, y: 0, width: 140, height: 100))
    }

    func testResizeStandardizesWhenTheDragCrossesTheAnchor() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

        // Drag the bottom-right corner up-left past the origin: the rectangle flips but stays positive.
        let resized = ResizeHandle.bottomRight.resizing(rect, to: CGPoint(x: -30, y: -20))

        XCTAssertEqual(resized, CGRect(x: -30, y: -20, width: 30, height: 20))
    }

    // MARK: - Helpers

    private func rectangle(_ rect: CGRect) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .rectangle(rect), style: .default)
    }
}
