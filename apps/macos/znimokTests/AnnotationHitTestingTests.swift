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

        XCTAssertEqual(handle, .rectangle(.bottomRight))
    }

    func testHandleHitTestPrefersACornerOverANearbyEdge() {
        let annotation = rectangle(CGRect(x: 0, y: 0, width: 100, height: 100))

        // Near the top-right corner; a large radius also catches the `top`/`right` edges — the corner
        // must win.
        let handle = AnnotationHitTesting.handle(of: annotation,
                                                 at: CGPoint(x: 100, y: 0),
                                                 radius: 60)

        XCTAssertEqual(handle, .rectangle(.topRight))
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

    // MARK: - Arrow geometry & hit-testing

    func testArrowBoundingRectSpansItsEndpoints() {
        let shape = Annotation.Shape.arrow(start: CGPoint(x: 10, y: 80), end: CGPoint(x: 110, y: 20))

        XCTAssertEqual(shape.boundingRect, CGRect(x: 10, y: 20, width: 100, height: 60))
    }

    func testArrowBodyIsHitOnlyWithinTheGrabTolerance() {
        let shape = Annotation.Shape.arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0))

        XCTAssertTrue(shape.contains(CGPoint(x: 50, y: 3), tolerance: 5))   // on the line
        XCTAssertFalse(shape.contains(CGPoint(x: 50, y: 20), tolerance: 5)) // well off it
    }

    func testArrowEndpointHandlesAreHitByProximity() {
        let arrow = arrow(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        XCTAssertEqual(AnnotationHitTesting.handle(of: arrow, at: CGPoint(x: 2, y: 1), radius: 6),
                       .arrowStart)
        XCTAssertEqual(AnnotationHitTesting.handle(of: arrow, at: CGPoint(x: 98, y: 2), radius: 6),
                       .arrowEnd)
        XCTAssertNil(AnnotationHitTesting.handle(of: arrow, at: CGPoint(x: 50, y: 0), radius: 6))
    }

    func testTopmostPicksAnArrowAlongItsLineWithinTolerance() {
        let arrow = arrow(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 100))

        let hit = AnnotationHitTesting.topmost(in: [arrow], at: CGPoint(x: 52, y: 48), tolerance: 6)

        XCTAssertEqual(hit, arrow.id)
    }

    // MARK: - Shift-constraint geometry

    func testSquareCornerUsesTheLargerDimensionAndKeepsDirection() {
        XCTAssertEqual(AnnotationGeometry.squareCorner(from: .zero, to: CGPoint(x: 100, y: 40)),
                       CGPoint(x: 100, y: 100))
        XCTAssertEqual(AnnotationGeometry.squareCorner(from: .zero, to: CGPoint(x: -3, y: -90)),
                       CGPoint(x: -90, y: -90))
    }

    func testAngleSnappedConstrainsAShallowDragToHorizontal() {
        let snapped = AnnotationGeometry.angleSnapped(CGPoint(x: 100, y: 8), around: .zero)

        XCTAssertEqual(snapped.y, 0, accuracy: 0.0001)
        XCTAssertEqual(snapped.x, CGPoint(x: 100, y: 8).distance(to: .zero), accuracy: 0.0001)
    }

    func testAngleSnappedConstrainsADiagonalDragTo45Degrees() {
        let snapped = AnnotationGeometry.angleSnapped(CGPoint(x: 100, y: 90), around: .zero)

        XCTAssertEqual(snapped.x, snapped.y, accuracy: 0.0001) // exactly 45°
    }

    func testArrowheadWingsSitBehindAndAcrossTheTip() {
        let (left, right) = AnnotationGeometry.arrowheadWings(
            from: CGPoint(x: 0, y: 0), to: CGPoint(x: 10, y: 0), length: 4, width: 4)

        // Tip points +x: the back edge is 4 behind the tip (x = 6), spread ±2 across.
        XCTAssertEqual(left, CGPoint(x: 6, y: -2))
        XCTAssertEqual(right, CGPoint(x: 6, y: 2))
    }

    // MARK: - Line geometry & hit-testing

    func testLineBoundingRectSpansItsEndpoints() {
        let shape = Annotation.Shape.line(start: CGPoint(x: 10, y: 80), end: CGPoint(x: 110, y: 20))

        XCTAssertEqual(shape.boundingRect, CGRect(x: 10, y: 20, width: 100, height: 60))
    }

    func testLineBodyIsHitOnlyWithinTheGrabTolerance() {
        let shape = Annotation.Shape.line(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0))

        XCTAssertTrue(shape.contains(CGPoint(x: 50, y: 3), tolerance: 5))   // on the segment
        XCTAssertFalse(shape.contains(CGPoint(x: 50, y: 20), tolerance: 5)) // well off it
    }

    func testLineEndpointHandlesAreHitByProximity() {
        let segment = line(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        XCTAssertEqual(AnnotationHitTesting.handle(of: segment, at: CGPoint(x: 2, y: 1), radius: 6),
                       .lineStart)
        XCTAssertEqual(AnnotationHitTesting.handle(of: segment, at: CGPoint(x: 98, y: 2), radius: 6),
                       .lineEnd)
        XCTAssertNil(AnnotationHitTesting.handle(of: segment, at: CGPoint(x: 50, y: 0), radius: 6))
    }

    func testTopmostPicksALineAlongItsLineWithinTolerance() {
        let segment = line(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 100))

        let hit = AnnotationHitTesting.topmost(in: [segment], at: CGPoint(x: 52, y: 48), tolerance: 6)

        XCTAssertEqual(hit, segment.id)
    }

    func testAdjustingALineEndpointReshapesTheLine() {
        let reshaped = AnnotationHandle.lineEnd.adjusting(
            .line(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0)),
            to: CGPoint(x: 100, y: 40), constrained: false)

        XCTAssertEqual(reshaped, .line(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 40)))
    }

    // MARK: - Ellipse geometry & hit-testing

    func testEllipseBoundingRectIsItsBoundingBox() {
        let shape = Annotation.Shape.ellipse(CGRect(x: 10, y: 20, width: 100, height: 60))

        XCTAssertEqual(shape.boundingRect, CGRect(x: 10, y: 20, width: 100, height: 60))
    }

    func testEllipseBodyAndHandlesHitTestByItsBoundingBox() {
        let oval = ellipse(CGRect(x: 0, y: 0, width: 100, height: 100))

        // Selected by the box, not the curve — a corner well outside the ellipse outline still hits.
        XCTAssertTrue(oval.shape.contains(CGPoint(x: 5, y: 5)))
        XCTAssertEqual(AnnotationHitTesting.handle(of: oval, at: CGPoint(x: 98, y: 102), radius: 6),
                       .rectangle(.bottomRight))
    }

    func testResizingAnEllipseHandleReshapesTheEllipse() {
        let handle = AnnotationHandle.rectangle(.bottomRight)

        let reshaped = handle.adjusting(.ellipse(CGRect(x: 0, y: 0, width: 100, height: 100)),
                                        to: CGPoint(x: 150, y: 120), constrained: false)

        XCTAssertEqual(reshaped, .ellipse(CGRect(x: 0, y: 0, width: 150, height: 120)))
    }

    // MARK: - Redaction Band (ADR 0008)

    func testRenderOrderPutsRedactionsBeneathEveryOtherAnnotation() {
        // Redaction drawn *after* the rectangle — render order still sinks it to the bottom band.
        let box = rectangle(CGRect(x: 0, y: 0, width: 100, height: 100))
        let hidden = redaction(CGRect(x: 20, y: 20, width: 60, height: 60))

        let ordered = Annotation.renderOrder([box, hidden])

        XCTAssertEqual(ordered.map(\.id), [hidden.id, box.id])
    }

    func testRenderOrderKeepsCreationOrderWithinEachBand() {
        let firstBox = rectangle(CGRect(x: 0, y: 0, width: 50, height: 50))
        let firstRedaction = redaction(CGRect(x: 0, y: 0, width: 30, height: 30))
        let secondBox = rectangle(CGRect(x: 10, y: 10, width: 50, height: 50))
        let secondRedaction = redaction(CGRect(x: 10, y: 10, width: 30, height: 30))

        let ordered = Annotation.renderOrder([firstBox, firstRedaction, secondBox, secondRedaction])

        XCTAssertEqual(ordered.map(\.id),
                       [firstRedaction.id, secondRedaction.id, firstBox.id, secondBox.id])
    }

    func testTopmostFollowsTheVisualOrderAcrossBands() {
        // The redaction is the *newest* annotation but renders beneath the rectangle, so a click in
        // the overlap selects the rectangle — topmost-under-cursor is the visual top, not creation
        // order.
        let box = rectangle(CGRect(x: 0, y: 0, width: 100, height: 100))
        let hidden = redaction(CGRect(x: 50, y: 50, width: 100, height: 100))

        XCTAssertEqual(AnnotationHitTesting.topmost(in: [box, hidden], at: CGPoint(x: 75, y: 75)),
                       box.id)
        // Outside the rectangle the redaction is the visual top and is selectable.
        XCTAssertEqual(AnnotationHitTesting.topmost(in: [box, hidden], at: CGPoint(x: 120, y: 120)),
                       hidden.id)
    }

    func testRedactionBodyAndHandlesHitTestLikeARectangle() {
        let hidden = redaction(CGRect(x: 0, y: 0, width: 100, height: 100))

        XCTAssertTrue(hidden.shape.contains(CGPoint(x: 50, y: 50)))
        XCTAssertEqual(AnnotationHitTesting.handle(of: hidden, at: CGPoint(x: 98, y: 102), radius: 6),
                       .rectangle(.bottomRight))
    }

    func testResizingARedactionHandleReshapesTheRedaction() {
        let handle = AnnotationHandle.rectangle(.bottomRight)

        let reshaped = handle.adjusting(.redaction(CGRect(x: 0, y: 0, width: 100, height: 100)),
                                        to: CGPoint(x: 150, y: 120), constrained: false)

        XCTAssertEqual(reshaped, .redaction(CGRect(x: 0, y: 0, width: 150, height: 120)))
    }

    // MARK: - Helpers

    private func rectangle(_ rect: CGRect) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .rectangle(rect), style: .default)
    }

    private func redaction(_ rect: CGRect) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .redaction(rect), style: .default)
    }

    private func arrow(from start: CGPoint, to end: CGPoint) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .arrow(start: start, end: end), style: .default)
    }

    private func line(from start: CGPoint, to end: CGPoint) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .line(start: start, end: end), style: .default)
    }

    private func ellipse(_ rect: CGRect) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .ellipse(rect), style: .default)
    }
}

private extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat {
        ((x - other.x) * (x - other.x) + (y - other.y) * (y - other.y)).squareRoot()
    }
}
