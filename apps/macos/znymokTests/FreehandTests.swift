import XCTest
import CoreGraphics

/// Unit tests for `Freehand`: the pure Core geometry of a **Freehand** stroke (CONTEXT.md) — how
/// dragged samples are kept, how the stored points are smoothed with Catmull-Rom interpolation, how
/// a point hits the smoothed path, and how a bounding-box resize scales every point. View-free
/// (ADR 0004), in image pixels (ADR 0007).
final class FreehandTests: XCTestCase {

    // MARK: - Sampling

    func testTheFirstSampleIsAlwaysKept() {
        XCTAssertEqual(Freehand.appending(CGPoint(x: 5, y: 5), to: []), [CGPoint(x: 5, y: 5)])
    }

    func testASampleTooCloseToTheLastKeptPointIsDropped() {
        let start = [CGPoint(x: 10, y: 10)]
        let near = CGPoint(x: 10 + Freehand.minimumSpacing / 2, y: 10)

        XCTAssertEqual(Freehand.appending(near, to: start), start)
        XCTAssertEqual(Freehand.appending(CGPoint(x: 10, y: 10), to: start), start)
    }

    func testASampleAtLeastTheMinimumSpacingAwayIsKept() {
        let start = [CGPoint(x: 10, y: 10)]
        let far = CGPoint(x: 10, y: 10 + Freehand.minimumSpacing)

        XCTAssertEqual(Freehand.appending(far, to: start), start + [far])
    }

    // MARK: - Smoothing

    func testSmoothingPassesExactlyThroughEveryStoredPointInOrder() {
        let points = scribble

        let smoothed = Freehand.smoothed(points)

        XCTAssertEqual(smoothed.count, (points.count - 1) * Freehand.subdivisions + 1)
        for (index, point) in points.enumerated() {
            XCTAssertEqual(smoothed[index * Freehand.subdivisions], point)
        }
    }

    func testSmoothingAddsCurvedPointsBetweenTheStoredOnes() {
        // Between two corners of a zig-zag the smoothed path bows off the straight chord — it is a
        // curve, not the raw polyline.
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 40, y: 40), CGPoint(x: 80, y: 0),
                      CGPoint(x: 0, y: 40)]

        let smoothed = Freehand.smoothed(points)

        let between = smoothed[Freehand.subdivisions + Freehand.subdivisions / 2] // mid 2nd span
        let chordDistance = AnnotationGeometry.distance(from: between, toSegment: points[1], points[2])
        XCTAssertGreaterThan(chordDistance, 4)
    }

    func testSmoothingEvenlySpacedCollinearPointsStaysOnTheLine() {
        let points = (0...4).map { CGPoint(x: CGFloat($0) * 10, y: 7) }

        for point in Freehand.smoothed(points) {
            XCTAssertEqual(point.y, 7, accuracy: 1e-9)
        }
    }

    func testSmoothingFewerThanTwoPointsReturnsThemUnchanged() {
        XCTAssertEqual(Freehand.smoothed([]), [])
        XCTAssertEqual(Freehand.smoothed([CGPoint(x: 3, y: 4)]), [CGPoint(x: 3, y: 4)])
    }

    func testSmoothingIsTheCatmullRomCurveTheRendererUses() {
        // Every smoothed point lies on the uniform Catmull-Rom curve through the stored points —
        // the same curve `RoughStroke.catmullRom` builds.
        let points = scribble
        let curve = RoughStroke.catmullRom(through: points, closed: false)
        var spans: [RoughStroke.Edge] = []
        var start = points[0]
        for segment in curve {
            guard case .cubic(let control1, let control2, let end) = segment else { continue }
            spans.append(RoughStroke.Edge(start: start, control1: control1, control2: control2, end: end))
            start = end
        }

        let smoothed = Freehand.smoothed(points)

        for (spanIndex, span) in spans.enumerated() {
            for step in 0...Freehand.subdivisions {
                let expected = span.point(at: CGFloat(step) / CGFloat(Freehand.subdivisions))
                let actual = smoothed[spanIndex * Freehand.subdivisions + step]
                XCTAssertEqual(actual.x, expected.x, accuracy: 1e-9)
                XCTAssertEqual(actual.y, expected.y, accuracy: 1e-9)
            }
        }
    }

    // MARK: - Hit testing

    func testAPointOnTheSmoothedPathIsWithinTolerance() {
        let smoothed = Freehand.smoothed(scribble)
        let onPath = smoothed[Freehand.subdivisions + 1] // an interpolated point, not a stored one

        XCTAssertEqual(Freehand.distance(from: onPath, toStroke: scribble), 0, accuracy: 1e-9)
    }

    func testDistanceIsMeasuredToTheSmoothedPathNotTheRawPolyline() {
        // On a sharp zig-zag the curve bows off the raw chord, so the middle of a raw chord is
        // *not* on the stroke while the bowed point is.
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 40, y: 40), CGPoint(x: 80, y: 0),
                      CGPoint(x: 0, y: 40)]
        let smoothed = Freehand.smoothed(points)
        let bowed = smoothed[Freehand.subdivisions + Freehand.subdivisions / 2]
        let chordMiddle = CGPoint(x: 60, y: 20)

        XCTAssertEqual(Freehand.distance(from: bowed, toStroke: points), 0, accuracy: 1e-9)
        XCTAssertGreaterThan(Freehand.distance(from: chordMiddle, toStroke: points), 4)
    }

    func testAFreehandShapeIsHitOnlyWithinTheGrabTolerance() {
        let shape = Annotation.Shape.freehand(points: [CGPoint(x: 10, y: 50), CGPoint(x: 60, y: 50),
                                                       CGPoint(x: 110, y: 50)])

        XCTAssertTrue(shape.contains(CGPoint(x: 60, y: 54), tolerance: 6))
        XCTAssertFalse(shape.contains(CGPoint(x: 60, y: 60), tolerance: 6))
        // Inside the bounding box is not enough: the grab band follows the stroke.
        XCTAssertFalse(Annotation.Shape.freehand(points: scribble)
            .contains(CGPoint(x: 0, y: 200), tolerance: 6))
    }

    func testTheDistanceToAOnePointStrokeIsTheDistanceToThatPoint() {
        XCTAssertEqual(Freehand.distance(from: CGPoint(x: 3, y: 4), toStroke: [.zero]), 5, accuracy: 1e-9)
    }

    // MARK: - Bounding box and resize

    func testTheBoundingRectSpansEveryStoredPoint() {
        let shape = Annotation.Shape.freehand(points: [CGPoint(x: 30, y: 80), CGPoint(x: 10, y: 20),
                                                       CGPoint(x: 90, y: 40)])

        XCTAssertEqual(shape.boundingRect, CGRect(x: 10, y: 20, width: 80, height: 60))
    }

    func testScalingMapsEveryPointProportionallyIntoTheNewBox() {
        let points = [CGPoint(x: 10, y: 20), CGPoint(x: 50, y: 40), CGPoint(x: 90, y: 80)]
        let from = CGRect(x: 10, y: 20, width: 80, height: 60)
        let to = CGRect(x: 110, y: 20, width: 40, height: 120)

        let scaled = Freehand.scaled(points, from: from, to: to)

        XCTAssertEqual(scaled, [CGPoint(x: 110, y: 20), CGPoint(x: 130, y: 60), CGPoint(x: 150, y: 140)])
    }

    func testScalingAFlatStrokeTranslatesItAlongItsFlatAxis() {
        // A perfectly horizontal stroke has no height to scale; it keeps its offset in that axis.
        let points = [CGPoint(x: 0, y: 50), CGPoint(x: 100, y: 50)]

        let scaled = Freehand.scaled(points, from: CGRect(x: 0, y: 50, width: 100, height: 0),
                                     to: CGRect(x: 0, y: 70, width: 50, height: 30))

        XCTAssertEqual(scaled, [CGPoint(x: 0, y: 70), CGPoint(x: 50, y: 70)])
    }

    func testDraggingAResizeHandleScalesEveryPointWithTheBox() {
        let shape = Annotation.Shape.freehand(points: [CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 100),
                                                       CGPoint(x: 100, y: 50)])

        let resized = AnnotationHandle.rectangle(.bottomRight)
            .adjusting(shape, to: CGPoint(x: 200, y: 50), constrained: false)

        XCTAssertEqual(resized, .freehand(points: [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 50),
                                                   CGPoint(x: 200, y: 25)]))
    }

    func testAFreehandStrokeHasBoundingBoxResizeHandles() {
        let annotation = Annotation(id: Annotation.ID(), shape: .freehand(points: scribble),
                                    style: .default)
        let box = annotation.boundingRect

        XCTAssertEqual(AnnotationHitTesting.handle(of: annotation,
                                                   at: CGPoint(x: box.maxX, y: box.maxY), radius: 4),
                       .rectangle(.bottomRight))
    }

    func testOffsettingMovesEveryPoint() {
        let shape = Annotation.Shape.freehand(points: [CGPoint(x: 1, y: 2), CGPoint(x: 3, y: 4)])

        XCTAssertEqual(shape.offset(by: CGVector(dx: 10, dy: -1)),
                       .freehand(points: [CGPoint(x: 11, y: 1), CGPoint(x: 13, y: 3)]))
    }

    // MARK: - Helpers

    /// A wandering stroke with uneven spacing, as a drag would sample it.
    private let scribble: [CGPoint] = [
        CGPoint(x: 20, y: 40), CGPoint(x: 34, y: 31), CGPoint(x: 52, y: 30), CGPoint(x: 61, y: 47),
        CGPoint(x: 58, y: 70), CGPoint(x: 80, y: 86), CGPoint(x: 120, y: 74), CGPoint(x: 131, y: 52),
    ]
}
