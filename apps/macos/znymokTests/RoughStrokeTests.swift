import XCTest
import CoreGraphics

/// Unit tests for `RoughStroke`: the pure Core generator behind **Hand-Drawn Style** (ADR 0012).
/// The contract under test is the generator's output value — deterministic, seeded from the
/// annotation identity's UUID bytes, translation-invariant, smooth under resizing, and exact at a
/// Line's and an Arrow's stored endpoints (and at the arrowhead tip), with a Rectangle's corners
/// overshooting and its fill following its first pass — never the internal sequence of random draws.
final class RoughStrokeTests: XCTestCase {

    // MARK: - Determinism

    func testTheSameIdentityAndGeometryGiveAnIdenticalValue() {
        let line = makeLine(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let first = RoughStroke.geometry(for: line, displayScale: 2, rendering: .rough)
        let second = RoughStroke.geometry(for: line, displayScale: 2, rendering: .rough)

        XCTAssertNotNil(first)
        XCTAssertEqual(first, second)
    }

    func testAFixedIdentityGivesAPathWithNoPerProcessRandomness() {
        // Literal values: the wobble of this UUID must be the same in every process and on every
        // launch. If this fails after a deliberate PRNG/formula change, every existing annotation
        // has been re-rolled (ADR 0012).
        let line = makeLine(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let points = allPoints(rough(line, displayScale: 2))

        let expected: [CGPoint] = [
            CGPoint(x: 20, y: 30),
            CGPoint(x: 76.77963591917865, y: 44.50966799438592),
            CGPoint(x: 163.30046696898407, y: 76.91301397357863),
            CGPoint(x: 220, y: 90),
            CGPoint(x: 20, y: 30),
            CGPoint(x: 69.69407110865552, y: 48.25143534568386),
            CGPoint(x: 147.61899870258216, y: 69.80844091262294),
            CGPoint(x: 220, y: 90),
        ]
        XCTAssertEqual(points.count, expected.count)
        for (actual, wanted) in zip(points, expected) {
            XCTAssertEqual(actual.x, wanted.x, accuracy: 1e-6)
            XCTAssertEqual(actual.y, wanted.y, accuracy: 1e-6)
        }
    }

    func testTheSeedComesFromTheUUIDBytes() {
        // 64-bit FNV-1a over 16 zero bytes, computed independently of the implementation.
        let zero = Annotation.ID(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!)

        XCTAssertEqual(RoughStroke.seed(for: zero), 0x8820_1fb9_60ff_6465)
        XCTAssertNotEqual(RoughStroke.seed(for: zero), RoughStroke.seed(for: fixedID))
    }

    func testTheRandomSequenceIsFixedAndStaysInTheUnitRange() {
        // SplitMix64's published first output for seed 0.
        var reference = RoughStroke.Random(seed: 0)
        XCTAssertEqual(reference.next(), 0xe220_a839_7b1d_cdaf)

        var random = RoughStroke.Random(seed: 87)
        for _ in 0..<1_000 {
            let draw = random.nextUnit()
            XCTAssertGreaterThanOrEqual(draw, 0)
            XCTAssertLessThan(draw, 1)
        }
    }

    func testDifferentIdentitiesGiveDifferentPaths() {
        let start = CGPoint(x: 20, y: 30), end = CGPoint(x: 220, y: 90)
        let one = makeLine(from: start, to: end)
        let other = makeLine(from: start, to: end,
                             id: Annotation.ID(UUID(uuidString: "0F0E0D0C-0B0A-4908-8706-050403020100")!))

        XCTAssertNotEqual(rough(one, displayScale: 2), rough(other, displayScale: 2))
    }

    // MARK: - Stability

    func testATranslatedLineGivesTheSamePathOffset() {
        let offset = CGVector(dx: 137.25, dy: -41.5)
        let line = makeLine(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))
        var moved = line
        moved.shape = line.shape.offset(by: offset)

        let original = allPoints(rough(line, displayScale: 2))
        let translated = allPoints(rough(moved, displayScale: 2))

        XCTAssertEqual(original.count, translated.count)
        for (before, after) in zip(original, translated) {
            XCTAssertEqual(after.x, before.x + offset.dx, accuracy: 1e-9)
            XCTAssertEqual(after.y, before.y + offset.dy, accuracy: 1e-9)
        }
    }

    func testASmallSizeChangeGivesASmallChangeInEveryPoint() {
        // No popping: dragging an endpoint by half a pixel moves every path point by less than a
        // pixel — across the whole range, including through the length where the amplitude cap
        // (12% of the length) stops applying.
        let start = CGPoint(x: 20, y: 30)
        var previous = allPoints(rough(makeLine(from: start, to: start), displayScale: 2))

        for step in 1...400 {
            let end = CGPoint(x: start.x + CGFloat(step) * 0.5, y: start.y + CGFloat(step) * 0.2)
            let current = allPoints(rough(makeLine(from: start, to: end), displayScale: 2))

            XCTAssertEqual(current.count, previous.count)
            for (before, after) in zip(previous, current) {
                XCTAssertLessThan(hypot(after.x - before.x, after.y - before.y), 1,
                                  "a point jumped at step \(step)")
            }
            previous = current
        }
    }

    func testAZeroLengthLineCollapsesToItsPointWithoutNaN() {
        // The first drag frame: start == end.
        let point = CGPoint(x: 64, y: 48)

        let geometry = rough(makeLine(from: point, to: point), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 2)
        for p in allPoints(geometry) {
            XCTAssertEqual(p, point)
        }
    }

    // MARK: - The Line's shape

    func testBothPassesStartAndEndExactlyOnTheStoredEndpoints() {
        // Awkward fractional endpoints, so a round trip through a local frame would show.
        let start = CGPoint(x: 20.1, y: 30.7), end = CGPoint(x: 220.3, y: 90.9)

        let geometry = rough(makeLine(from: start, to: end), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 2) // the double pass
        for pass in geometry.strokes {
            XCTAssertEqual(pass.count, 2)
            XCTAssertEqual(pass.first, .move(to: start))
            guard case .cubic(_, _, let to)? = pass.last else {
                return XCTFail("a pass is one cubic curve")
            }
            XCTAssertEqual(to, end)
        }
        XCTAssertNotEqual(geometry.strokes[0], geometry.strokes[1]) // independent draws per pass
    }

    func testALineHasNoFillOutline() {
        let line = makeLine(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        XCTAssertNil(rough(line, displayScale: 2).fill)
        XCTAssertNil(RoughStroke.geometry(for: line, displayScale: 2, rendering: .crisp)?.fill)
    }

    func testTheCrispInputReturnsTheExactIdealGeometry() {
        let start = CGPoint(x: 20.1, y: 30.7), end = CGPoint(x: 220.3, y: 90.9)
        let line = makeLine(from: start, to: end)

        let crisp = RoughStroke.geometry(for: line, displayScale: 2, rendering: .crisp)

        XCTAssertEqual(crisp, RoughStroke.Geometry(fill: nil,
                                                   strokes: [[.move(to: start), .line(to: end)]]))
    }

    // MARK: - The Arrow (#88)

    func testTheSameArrowIdentityAndGeometryGiveAnIdenticalValue() {
        let arrow = makeArrow(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let first = RoughStroke.geometry(for: arrow, displayScale: 2, rendering: .rough)
        let second = RoughStroke.geometry(for: arrow, displayScale: 2, rendering: .rough)

        XCTAssertNotNil(first)
        XCTAssertEqual(first, second)
    }

    func testAFixedIdentityGivesAnArrowheadWithNoPerProcessRandomness() {
        // Literal values for the four arrowhead strokes (pass 1 left, pass 1 right, pass 2 left,
        // pass 2 right), cross-checked with an independent reimplementation of the formula.
        let arrow = makeArrow(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let head = Array(rough(arrow, displayScale: 2).strokes.dropFirst(2))
        let points = allPoints(RoughStroke.Geometry(fill: nil, strokes: head))

        let expected: [CGPoint] = [
            CGPoint(x: 210.60249883064805, y: 77.58696614580943),
            CGPoint(x: 210.17699382785264, y: 83.8207407119519),
            CGPoint(x: 215.05615189618044, y: 88.45098910851243),
            CGPoint(x: 220, y: 90),
            CGPoint(x: 204.11210119633355, y: 94.25916949866111),
            CGPoint(x: 210.12533707828965, y: 94.89518655067859),
            CGPoint(x: 214.1124039384863, y: 92.20537762017571),
            CGPoint(x: 220, y: 90),
            CGPoint(x: 208.44081153934357, y: 78.5902601837104),
            CGPoint(x: 212.58803148264755, y: 80.9130125915238),
            CGPoint(x: 216.05943573188372, y: 85.96432136547851),
            CGPoint(x: 220, y: 90),
            CGPoint(x: 204.81151867718728, y: 92.69272634087743),
            CGPoint(x: 208.69993241179603, y: 93.43532002850301),
            CGPoint(x: 215.57934440655401, y: 90.321668421204),
            CGPoint(x: 220, y: 90),
        ]
        XCTAssertEqual(points.count, expected.count)
        for (actual, wanted) in zip(points, expected) {
            XCTAssertEqual(actual.x, wanted.x, accuracy: 1e-6)
            XCTAssertEqual(actual.y, wanted.y, accuracy: 1e-6)
        }
    }

    func testDifferentIdentitiesGiveDifferentArrows() {
        let start = CGPoint(x: 20, y: 30), end = CGPoint(x: 220, y: 90)
        let one = makeArrow(from: start, to: end)
        let other = makeArrow(from: start, to: end,
                              id: Annotation.ID(UUID(uuidString: "0F0E0D0C-0B0A-4908-8706-050403020100")!))

        let first = rough(one, displayScale: 2), second = rough(other, displayScale: 2)

        XCTAssertNotEqual(Array(first.strokes.prefix(2)), Array(second.strokes.prefix(2))) // the shaft
        XCTAssertNotEqual(Array(first.strokes.dropFirst(2)), Array(second.strokes.dropFirst(2))) // the head
    }

    func testATranslatedArrowGivesTheSamePathOffset() {
        let offset = CGVector(dx: 137.25, dy: -41.5)
        let arrow = makeArrow(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))
        var moved = arrow
        moved.shape = arrow.shape.offset(by: offset)

        let original = allPoints(rough(arrow, displayScale: 2))
        let translated = allPoints(rough(moved, displayScale: 2))

        XCTAssertEqual(original.count, 24) // 6 strokes × (start, two controls, end)
        XCTAssertEqual(original.count, translated.count)
        for (before, after) in zip(original, translated) {
            XCTAssertEqual(after.x, before.x + offset.dx, accuracy: 1e-9)
            XCTAssertEqual(after.y, before.y + offset.dy, accuracy: 1e-9)
        }
    }

    func testDraggingAnArrowEndpointDeformsItSmoothly() {
        // No popping: dragging the tip by about half a pixel moves every path point — shaft and
        // arrowhead — by less than a pixel, across the whole range. The sweep starts at a non-zero
        // length: the ideal arrowhead itself only exists once the Arrow has a direction
        // (`AnnotationGeometry.arrowheadWings`), which is unchanged, pre-existing behaviour.
        let start = CGPoint(x: 20, y: 30)
        func arrow(step: Int) -> Annotation {
            makeArrow(from: start, to: CGPoint(x: start.x + CGFloat(step) * 0.5,
                                               y: start.y + CGFloat(step) * 0.2))
        }
        var previous = allPoints(rough(arrow(step: 1), displayScale: 2))

        for step in 2...400 {
            let current = allPoints(rough(arrow(step: step), displayScale: 2))

            XCTAssertEqual(current.count, 24)
            XCTAssertEqual(current.count, previous.count)
            for (before, after) in zip(previous, current) {
                XCTAssertLessThan(hypot(after.x - before.x, after.y - before.y), 1,
                                  "a point jumped at step \(step)")
            }
            previous = current
        }
    }

    func testAZeroLengthArrowCollapsesToItsPointWithoutNaN() {
        // The first drag frame: start == end, so there is no direction and no arrowhead yet.
        let point = CGPoint(x: 64, y: 48)

        let geometry = rough(makeArrow(from: point, to: point), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 6)
        for p in allPoints(geometry) {
            XCTAssertEqual(p, point)
        }
    }

    func testAnArrowsShaftPassesStartAndEndExactlyOnTheStoredEndpoints() {
        let start = CGPoint(x: 20.1, y: 30.7), end = CGPoint(x: 220.3, y: 90.9)

        let geometry = rough(makeArrow(from: start, to: end), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 6) // 2 shaft passes + 2 wings × 2 passes
        for pass in geometry.strokes.prefix(2) {
            XCTAssertEqual(pass.count, 2)
            XCTAssertEqual(pass.first, .move(to: start))
            guard case .cubic(_, _, let to)? = pass.last else {
                return XCTFail("a pass is one cubic curve")
            }
            XCTAssertEqual(to, end)
        }
    }

    func testAnArrowsShaftIsRoughExactlyLikeALine() {
        let start = CGPoint(x: 20.1, y: 30.7), end = CGPoint(x: 220.3, y: 90.9)

        let arrow = rough(makeArrow(from: start, to: end), displayScale: 2)
        let line = rough(makeLine(from: start, to: end), displayScale: 2)

        XCTAssertEqual(line.strokes.count, 2)
        XCTAssertEqual(Array(arrow.strokes.prefix(2)), line.strokes)
    }

    func testEveryArrowheadStrokeEndsExactlyOnTheTipAndOnlyTheWingEndsDrift() {
        // Awkward fractional endpoints, so a round trip through a local frame would show.
        let start = CGPoint(x: 20.1, y: 30.7), end = CGPoint(x: 220.3, y: 90.9)
        let arrow = makeArrow(from: start, to: end)
        let head = AnnotationGeometry.arrowheadMetrics(strokeWidth: arrow.style.strokeWidth)
        let (left, right) = AnnotationGeometry.arrowheadWings(from: start, to: end,
                                                             length: head.length, width: head.width)
        // A wing edge's effective amplitude: capped at 12% of its length, times the pass factor.
        let wingLength = hypot(left.x - end.x, left.y - end.y)
        let cap = min(RoughStroke.amplitude(displayScale: 2), wingLength * RoughStroke.lengthCap)

        let wings = Array(rough(arrow, displayScale: 2).strokes.dropFirst(2))

        XCTAssertEqual(wings.count, 4)
        for (index, wing) in wings.enumerated() {
            XCTAssertEqual(wing.count, 2)
            guard case .move(let from)? = wing.first, case .cubic(_, _, let to)? = wing.last else {
                return XCTFail("a wing is one cubic curve")
            }
            XCTAssertEqual(to, end) // the tip is exact, on both passes
            let ideal = index % 2 == 0 ? left : right
            let limit = cap * RoughStroke.passFactors[index / 2]
            XCTAssertNotEqual(from, ideal) // the wing end drifts…
            XCTAssertLessThanOrEqual(abs(from.x - ideal.x), limit + 1e-9) // …within the amplitude
            XCTAssertLessThanOrEqual(abs(from.y - ideal.y), limit + 1e-9)
        }
        if wings.count == 4 { XCTAssertNotEqual(wings[0], wings[2]) } // independent draws per pass
    }

    func testTheArrowheadSizeStillFollowsTheStrokeWidth() {
        // Every discrete stroke width: the rough wings sit on the existing arrowhead geometry for
        // that width (3.5 × the width long, 4 × across), give or take the wobble.
        let start = CGPoint(x: 20, y: 100), end = CGPoint(x: 320, y: 100)
        let amplitude = RoughStroke.amplitude(displayScale: 2)

        for strokeWidth: CGFloat in [1, 2, 4, 8, 12] {
            var arrow = makeArrow(from: start, to: end)
            arrow.style.strokeWidth = strokeWidth

            let wings = Array(rough(arrow, displayScale: 2).strokes.dropFirst(2))

            XCTAssertEqual(wings.count, 4)
            for wing in wings {
                guard case .move(let from)? = wing.first else { return XCTFail("a wing starts with a move") }
                XCTAssertEqual(from.x, end.x - strokeWidth * 3.5, accuracy: amplitude)
                XCTAssertEqual(abs(from.y - end.y), strokeWidth * 2, accuracy: amplitude)
            }
        }
    }

    func testTheTwoWingsOfAnArrowheadSitOnOppositeSidesOfTheShaft() {
        var arrow = makeArrow(from: CGPoint(x: 20, y: 100), to: CGPoint(x: 320, y: 100))
        arrow.style.strokeWidth = 12

        let sides = rough(arrow, displayScale: 2).strokes.dropFirst(2).map { wing -> CGFloat in
            guard case .move(let from)? = wing.first else { return 0 }
            return from.y - 100
        }

        XCTAssertEqual(sides.count, 4)
        XCTAssertEqual(sides.map { $0 > 0 }, [sides[0] > 0, !(sides[0] > 0), sides[0] > 0, !(sides[0] > 0)])
    }

    func testAnArrowsShaftDoesNotDependOnTheStrokeWidth() {
        let start = CGPoint(x: 20, y: 30), end = CGPoint(x: 220, y: 90)
        var thin = makeArrow(from: start, to: end)
        thin.style.strokeWidth = 1
        var wide = thin
        wide.style.strokeWidth = 12

        let thinShaft = Array(rough(thin, displayScale: 2).strokes.prefix(2))
        let wideShaft = Array(rough(wide, displayScale: 2).strokes.prefix(2))

        XCTAssertEqual(thinShaft.count, 2)
        XCTAssertEqual(thinShaft, wideShaft)
    }

    func testAnArrowsShaftAmplitudeDoublesBetweenDisplayScaleOneAndTwo() {
        let arrow = makeArrow(from: CGPoint(x: 0, y: 100), to: CGPoint(x: 400, y: 100))

        let atOne = controlPoints(RoughStroke.Geometry(
            fill: nil, strokes: Array(rough(arrow, displayScale: 1).strokes.prefix(2))))
        let atTwo = controlPoints(RoughStroke.Geometry(
            fill: nil, strokes: Array(rough(arrow, displayScale: 2).strokes.prefix(2))))

        XCTAssertEqual(atOne.count, 4)
        XCTAssertEqual(atTwo.count, 4)
        for (one, two) in zip(atOne, atTwo) {
            XCTAssertEqual(two.y - 100, (one.y - 100) * 2, accuracy: 1e-9)
        }
    }

    func testAnArrowHasNoFillOutline() {
        let arrow = makeArrow(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        XCTAssertNotNil(RoughStroke.geometry(for: arrow, displayScale: 2, rendering: .rough))
        XCTAssertNil(rough(arrow, displayScale: 2).fill)
        XCTAssertNil(RoughStroke.geometry(for: arrow, displayScale: 2, rendering: .crisp)?.fill)
    }

    func testTheCrispInputReturnsTheArrowsExactIdealGeometry() {
        // The ideal Arrow, as one stroke: the straight shaft, then the open "V" head running
        // through the tip, sized by the existing arrowhead geometry.
        let start = CGPoint(x: 20.1, y: 30.7), end = CGPoint(x: 220.3, y: 90.9)
        var arrow = makeArrow(from: start, to: end)
        arrow.style.strokeWidth = 8
        let (left, right) = AnnotationGeometry.arrowheadWings(from: start, to: end, length: 28, width: 32)

        let crisp = RoughStroke.geometry(for: arrow, displayScale: 2, rendering: .crisp)

        XCTAssertEqual(crisp, RoughStroke.Geometry(fill: nil, strokes: [
            [.move(to: start), .line(to: end),
             .move(to: left), .line(to: end), .line(to: right)],
        ]))
    }

    // MARK: - The Rectangle (#89)

    func testTheSameRectangleIdentityAndGeometryGiveAnIdenticalValue() {
        let rectangle = makeRectangle(CGRect(x: 20, y: 30, width: 200, height: 60))

        let first = RoughStroke.geometry(for: rectangle, displayScale: 2, rendering: .rough)
        let second = RoughStroke.geometry(for: rectangle, displayScale: 2, rendering: .rough)

        XCTAssertNotNil(first)
        XCTAssertEqual(first, second)
    }

    func testAFixedIdentityGivesARectangleWithNoPerProcessRandomness() {
        // Literal values for the eight edge strokes (pass 1 top, right, bottom, left, then pass 2),
        // cross-checked with an independent reimplementation of the formula.
        let rectangle = makeRectangle(CGRect(x: 20, y: 30, width: 200, height: 60))

        let points = allPoints(rough(rectangle, displayScale: 2))

        let expected: [CGPoint] = [
            CGPoint(x: 20.667045181257173, y: 30.66165044312937),
            CGPoint(x: 88.45356067242582, y: 30.516902366846168),
            CGPoint(x: 143.76460234039382, y: 34.00860531899016),
            CGPoint(x: 220.06461759241475, y: 28.143493816848693),
            CGPoint(x: 218.80022076726772, y: 28.654179991541284),
            CGPoint(x: 220.3329600364944, y: 47.161748327531726),
            CGPoint(x: 218.6509417208842, y: 73.00583060324306),
            CGPoint(x: 222.53310326013371, y: 95.76901994454175),
            CGPoint(x: 226.60799999380257, y: 90.19889620435787),
            CGPoint(x: 154.52719661006526, y: 86.19136373489505),
            CGPoint(x: 84.73930737673547, y: 86.94557919402038),
            CGPoint(x: 12.910791469713567, y: 90.7778756780839),
            CGPoint(x: 21.724042728504866, y: 91.12202155678372),
            CGPoint(x: 27.612027933267036, y: 70.74634900919098),
            CGPoint(x: 23.26174111789674, y: 47.22487259735039),
            CGPoint(x: 23.81269793773708, y: 30.257219886071198),
            CGPoint(x: 16.714766472830846, y: 29.108386433055628),
            CGPoint(x: 84.30894625646064, y: 29.03068926350394),
            CGPoint(x: 168.38945210816533, y: 27.58926953812427),
            CGPoint(x: 224.04472253112658, y: 28.042290442436766),
            CGPoint(x: 220.93464437596475, y: 27.734849792690262),
            CGPoint(x: 220.57637652070008, y: 42.524831960968456),
            CGPoint(x: 223.2759485757043, y: 72.98033880108264),
            CGPoint(x: 218.32655613410432, y: 91.85308748183579),
            CGPoint(x: 220.85918549803424, y: 88.97481103133633),
            CGPoint(x: 164.14668803766475, y: 88.97347038657577),
            CGPoint(x: 97.04016494490197, y: 90.73505414329428),
            CGPoint(x: 15.770592961974351, y: 90.70334158562923),
            CGPoint(x: 19.58564943596842, y: 90.8468907327691),
            CGPoint(x: 17.513988985863246, y: 66.69984136063381),
            CGPoint(x: 18.321577020789697, y: 46.45829192267894),
            CGPoint(x: 22.390897526742148, y: 28.814255855683392),
        ]
        XCTAssertEqual(points.count, expected.count)
        for (actual, wanted) in zip(points, expected) {
            XCTAssertEqual(actual.x, wanted.x, accuracy: 1e-6)
            XCTAssertEqual(actual.y, wanted.y, accuracy: 1e-6)
        }
    }

    func testDifferentIdentitiesGiveDifferentRectangles() {
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)
        let one = makeRectangle(rect)
        let other = makeRectangle(rect, id: Annotation.ID(UUID(uuidString: "0F0E0D0C-0B0A-4908-8706-050403020100")!))

        XCTAssertNotEqual(rough(one, displayScale: 2), rough(other, displayScale: 2))
    }

    func testATranslatedRectangleGivesTheSamePathAndFillOutlineOffset() {
        let offset = CGVector(dx: 137.25, dy: -41.5)
        let rectangle = makeRectangle(CGRect(x: 20, y: 30, width: 200, height: 60))
        var moved = rectangle
        moved.shape = rectangle.shape.offset(by: offset)

        let before = rough(rectangle, displayScale: 2), after = rough(moved, displayScale: 2)
        let original = allPoints(before) + points(of: before.fill ?? [])
        let translated = allPoints(after) + points(of: after.fill ?? [])

        XCTAssertEqual(original.count, 32 + 16) // 8 strokes × 4 points, plus the outline
        XCTAssertEqual(original.count, translated.count)
        for (before, after) in zip(original, translated) {
            XCTAssertEqual(after.x, before.x + offset.dx, accuracy: 1e-9)
            XCTAssertEqual(after.y, before.y + offset.dy, accuracy: 1e-9)
        }
    }

    func testResizingARectangleDeformsItSmoothly() {
        // No popping: growing the Rectangle from zero size (the first drag frame) by about half a
        // pixel per step moves every path point — strokes and fill outline — by less than a pixel,
        // across the whole range, including through the sizes where the per-edge amplitude cap
        // stops applying.
        func points(step: Int) -> [CGPoint] {
            let geometry = rough(makeRectangle(CGRect(x: 20, y: 30, width: CGFloat(step) * 0.5,
                                                      height: CGFloat(step) * 0.2)), displayScale: 2)
            return allPoints(geometry) + self.points(of: geometry.fill ?? [])
        }
        var previous = points(step: 0)

        for step in 1...400 {
            let current = points(step: step)

            XCTAssertEqual(current.count, 48)
            XCTAssertEqual(current.count, previous.count)
            for (before, after) in zip(previous, current) {
                XCTAssertLessThan(hypot(after.x - before.x, after.y - before.y), 1,
                                  "a point jumped at step \(step)")
            }
            previous = current
        }
    }

    func testResizingARectangleByItsTopLeftHandleDeformsItSmoothly() {
        // The handle that moves the Rectangle's own origin: the far corner stays put and nothing
        // pops, although the wobble is generated relative to that moving origin.
        let far = CGPoint(x: 240, y: 130)
        func points(step: Int) -> [CGPoint] {
            let origin = CGPoint(x: far.x - CGFloat(step) * 0.5, y: far.y - CGFloat(step) * 0.2)
            return allPoints(rough(makeRectangle(CGRect(x: origin.x, y: origin.y, width: far.x - origin.x,
                                                        height: far.y - origin.y)), displayScale: 2))
        }
        var previous = points(step: 0)

        for step in 1...400 {
            let current = points(step: step)

            XCTAssertEqual(current.count, previous.count)
            for (before, after) in zip(previous, current) {
                XCTAssertLessThan(hypot(after.x - before.x, after.y - before.y), 1,
                                  "a point jumped at step \(step)")
            }
            previous = current
        }
    }

    func testAZeroSizeRectangleCollapsesToItsPointWithoutNaN() {
        // The first drag frame.
        let point = CGPoint(x: 64, y: 48)

        let geometry = rough(makeRectangle(CGRect(origin: point, size: .zero)), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 8)
        for p in allPoints(geometry) + points(of: geometry.fill ?? []) {
            XCTAssertEqual(p, point)
        }
    }

    func testARectangleIsFourIndependentEdgesOnEachOfTwoPasses() {
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)

        let strokes = rough(makeRectangle(rect), displayScale: 2).strokes

        XCTAssertEqual(strokes.count, 8) // 4 edges × the double pass
        for edge in strokes {
            XCTAssertEqual(edge.count, 2) // each edge is its own stroke: one cubic curve
            guard case .move? = edge.first, case .cubic? = edge.last else {
                return XCTFail("an edge is a move and one cubic curve")
            }
        }
        for (index, edge) in strokes.enumerated() { // independent draws for every edge
            XCTAssertFalse(strokes.dropFirst(index + 1).contains(edge))
        }
        // Each edge runs near its own side, in the order top, right, bottom, left on both passes:
        // within the amplitude's reach (4 px × (bow 1.5 + jitter 1)) of that side's line.
        guard strokes.count == 8 else { return }
        for pass in 0..<2 {
            for p in points(of: strokes[pass * 4]) { XCTAssertEqual(p.y, rect.minY, accuracy: 10) }
            for p in points(of: strokes[pass * 4 + 1]) { XCTAssertEqual(p.x, rect.maxX, accuracy: 10) }
            for p in points(of: strokes[pass * 4 + 2]) { XCTAssertEqual(p.y, rect.maxY, accuracy: 10) }
            for p in points(of: strokes[pass * 4 + 3]) { XCTAssertEqual(p.x, rect.minX, accuracy: 10) }
        }
    }

    func testRectangleCornersOvershootAndAreNotPinned() {
        // Every edge end is pushed outwards along its edge by 0 to 1.2 × the amplitude and then
        // jittered by up to the amplitude (times the pass factor) — so no end sits on its corner,
        // none falls short of it by more than the jitter, and none runs away from it.
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)
        let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
        let amplitude = RoughStroke.amplitude(displayScale: 2)
        let reach = amplitude * RoughStroke.cornerOvershoot

        let strokes = rough(makeRectangle(rect), displayScale: 2).strokes

        XCTAssertEqual(strokes.count, 8)
        var overshoots = 0
        for (index, edge) in strokes.enumerated() {
            guard case .move(let start)? = edge.first, case .cubic(_, _, let end)? = edge.last else {
                return XCTFail("an edge is a move and one cubic curve")
            }
            let a = corners[index % 4], b = corners[(index + 1) % 4]
            let length = hypot(b.x - a.x, b.y - a.y)
            let u = CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length)
            let jitter = amplitude * RoughStroke.passFactors[index / 4]
            // Signed distance past the corner, along the edge's own direction, and sideways drift.
            let before = (a.x - start.x) * u.x + (a.y - start.y) * u.y
            let after = (end.x - b.x) * u.x + (end.y - b.y) * u.y
            let startDrift = abs((start.x - a.x) * -u.y + (start.y - a.y) * u.x)
            let endDrift = abs((end.x - b.x) * -u.y + (end.y - b.y) * u.x)

            XCTAssertNotEqual(start, a)
            XCTAssertNotEqual(end, b)
            for along in [before, after] {
                XCTAssertGreaterThanOrEqual(along, -jitter - 1e-9)
                XCTAssertLessThanOrEqual(along, reach + jitter + 1e-9)
                if along > 0 { overshoots += 1 }
            }
            XCTAssertLessThanOrEqual(startDrift, jitter + 1e-9)
            XCTAssertLessThanOrEqual(endDrift, jitter + 1e-9)
        }
        XCTAssertGreaterThan(overshoots, 8, "most of the 16 edge ends should run past their corner")
    }

    func testARectangleReturnsAClosedFillOutlineFollowingItsFirstPass() {
        // The outline runs along the four first-pass edges in order — the very curves the strokes
        // paint on top — joined corner to corner by straight lines; the renderer closes it.
        let geometry = rough(makeRectangle(CGRect(x: 20, y: 30, width: 200, height: 60)), displayScale: 2)

        guard let outline = geometry.fill, geometry.strokes.count == 8 else {
            return XCTFail("a Rectangle has a fill outline and eight strokes")
        }
        var expected: RoughStroke.Subpath = []
        for edge in geometry.strokes.prefix(4) {
            guard case .move(let start)? = edge.first, let curve = edge.last else {
                return XCTFail("an edge is a move and one cubic curve")
            }
            expected.append(expected.isEmpty ? .move(to: start) : .line(to: start))
            expected.append(curve)
        }
        XCTAssertEqual(outline, expected)
        XCTAssertEqual(geometry.line, .round)
    }

    func testARectanglesGeometryDoesNotDependOnItsFillOrStrokeWidth() {
        // Rectangle Fill on or off is the renderer's business (it paints the outline only when the
        // style has a fill colour); the amplitude does not scale with the stroke width.
        let plain = makeRectangle(CGRect(x: 20, y: 30, width: 200, height: 60))
        var styled = plain
        styled.style.fillColor = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
        styled.style.strokeWidth = 12

        XCTAssertEqual(rough(plain, displayScale: 2), rough(styled, displayScale: 2))
    }

    func testAVerySmallRectangleStaysRecognisable() {
        // The amplitude cap applies per edge (12% of the edge's length), so on a 10 px square every
        // edge stays on its own side of the centre, where the uncapped 4 px amplitude could throw
        // an edge 10 px sideways — clean across the shape.
        let rect = CGRect(x: 50, y: 100, width: 10, height: 10)

        let strokes = rough(makeRectangle(rect), displayScale: 2).strokes

        XCTAssertEqual(strokes.count, 8)
        guard strokes.count == 8 else { return }
        for pass in 0..<2 {
            for p in points(of: strokes[pass * 4]) { XCTAssertLessThan(p.y, rect.midY) }
            for p in points(of: strokes[pass * 4 + 1]) { XCTAssertGreaterThan(p.x, rect.midX) }
            for p in points(of: strokes[pass * 4 + 2]) { XCTAssertGreaterThan(p.y, rect.midY) }
            for p in points(of: strokes[pass * 4 + 3]) { XCTAssertLessThan(p.x, rect.midX) }
        }
        // …and nothing strays more than 4 px outside the ideal bounding box.
        for p in allPoints(rough(makeRectangle(rect), displayScale: 2)) {
            XCTAssertTrue(rect.insetBy(dx: -4, dy: -4).contains(p), "\(p) strays from the small Rectangle")
        }
    }

    func testARectanglesWobbleDoublesBetweenDisplayScaleOneAndTwo() {
        // A large Rectangle (the 12% cap is far away): the sideways offset of the top edge's control
        // points from the ideal top side doubles exactly with the display scale.
        let rectangle = makeRectangle(CGRect(x: 0, y: 100, width: 400, height: 300))

        let atOne = controlPoints(RoughStroke.Geometry(
            fill: nil, strokes: Array(rough(rectangle, displayScale: 1).strokes.prefix(1))))
        let atTwo = controlPoints(RoughStroke.Geometry(
            fill: nil, strokes: Array(rough(rectangle, displayScale: 2).strokes.prefix(1))))

        XCTAssertEqual(atOne.count, 2)
        XCTAssertEqual(atTwo.count, 2)
        XCTAssertTrue(atOne.contains { abs($0.y - 100) > 0.05 }, "the edge should visibly wobble")
        for (one, two) in zip(atOne, atTwo) {
            XCTAssertEqual(two.y - 100, (one.y - 100) * 2, accuracy: 1e-9)
        }
    }

    func testTheCrispInputReturnsTheRectanglesExactIdealGeometry() {
        // The ideal Rectangle: one closed outline through the four stored corners, painted with
        // square (miter-joined) corners, and the same four corners as the fill outline.
        let rect = CGRect(x: 20.1, y: 30.7, width: 200.2, height: 60.2)
        let corners: RoughStroke.Subpath = [
            .move(to: CGPoint(x: rect.minX, y: rect.minY)), .line(to: CGPoint(x: rect.maxX, y: rect.minY)),
            .line(to: CGPoint(x: rect.maxX, y: rect.maxY)), .line(to: CGPoint(x: rect.minX, y: rect.maxY)),
        ]

        let crisp = RoughStroke.geometry(for: makeRectangle(rect), displayScale: 2, rendering: .crisp)

        XCTAssertEqual(crisp, RoughStroke.Geometry(fill: corners, strokes: [corners + [.close]],
                                                   line: .sharp))
    }

    func testOnlyAnAxisAlignedFourCornerOutlineIsABox() {
        // The crisp Rectangle's fill outline is recognised as its box (so the renderers can fill it
        // as a plain rect); a rough outline, or any other polygon, is not.
        let rect = CGRect(x: 20.25, y: 30.5, width: 200, height: 60)
        let rectangle = makeRectangle(rect)
        let crisp = RoughStroke.geometry(for: rectangle, displayScale: 2, rendering: .crisp)

        XCTAssertEqual(crisp?.fill.flatMap(RoughStroke.box(of:)), rect)
        XCTAssertNil(rough(rectangle, displayScale: 2).fill.flatMap(RoughStroke.box(of:)))
        XCTAssertNil(RoughStroke.box(of: [.move(to: CGPoint(x: 0, y: 0)), .line(to: CGPoint(x: 10, y: 1)),
                                          .line(to: CGPoint(x: 10, y: 10)), .line(to: CGPoint(x: 0, y: 10))]))
        XCTAssertNil(RoughStroke.box(of: [.move(to: .zero), .line(to: CGPoint(x: 10, y: 0))]))
    }

    func testAnEllipseStillRendersOutsideTheGenerator() {
        // The Ellipse stays crisp until #90.
        let ellipse = Annotation(id: fixedID, shape: .ellipse(CGRect(x: 20, y: 30, width: 200, height: 60)),
                                 style: .default)

        XCTAssertNil(RoughStroke.geometry(for: ellipse, displayScale: 2, rendering: .rough))
        XCTAssertNil(RoughStroke.geometry(for: ellipse, displayScale: 2, rendering: .crisp))
    }

    // MARK: - Amplitude

    func testAmplitudeIsTwoImagePixelsTimesTheDisplayScale() {
        XCTAssertEqual(RoughStroke.amplitude(displayScale: 1), 2)
        XCTAssertEqual(RoughStroke.amplitude(displayScale: 2), 4)
        XCTAssertEqual(RoughStroke.amplitude(displayScale: 0), 2) // a bogus scale never kills the wobble
    }

    func testAmplitudeDoublesBetweenDisplayScaleOneAndTwo() {
        // A long horizontal Line (the 12%-of-length cap is far away): each control point's sideways
        // offset from the ideal segment is the wobble, and it doubles exactly with the display scale.
        let line = makeLine(from: CGPoint(x: 0, y: 100), to: CGPoint(x: 400, y: 100))

        let atOne = controlPoints(rough(line, displayScale: 1))
        let atTwo = controlPoints(rough(line, displayScale: 2))

        XCTAssertEqual(atOne.count, 4)
        XCTAssertEqual(atTwo.count, 4)
        XCTAssertTrue(atOne.contains { abs($0.y - 100) > 0.05 }, "the Line should visibly wobble")
        for (one, two) in zip(atOne, atTwo) {
            XCTAssertEqual(two.y - 100, (one.y - 100) * 2, accuracy: 1e-9)
            XCTAssertEqual(two.x, one.x, accuracy: 1e-9) // position along the Line is unaffected
        }
    }

    func testAmplitudeDoesNotScaleWithStrokeWidth() {
        let start = CGPoint(x: 20, y: 30), end = CGPoint(x: 220, y: 90)
        var thin = makeLine(from: start, to: end)
        thin.style.strokeWidth = 1
        var wide = thin
        wide.style.strokeWidth = 12

        XCTAssertEqual(rough(thin, displayScale: 2), rough(wide, displayScale: 2))
    }

    func testTheWobbleShrinksWithAShortLine() {
        // Effective amplitude is capped at 12% of the length: a 10 px Line wobbles by at most
        // 1.2 px × (bow 1.5 + jitter 1) = 3 px sideways, not the full 4 px × 2.5.
        let line = makeLine(from: CGPoint(x: 50, y: 100), to: CGPoint(x: 60, y: 100))

        for control in controlPoints(rough(line, displayScale: 2)) {
            XCTAssertLessThanOrEqual(abs(control.y - 100), 3.0 + 1e-9)
            XCTAssertGreaterThan(control.x, 50)
            XCTAssertLessThan(control.x, 60)
        }
    }

    // MARK: - Shapes outside the generator

    func testShapesThatAreNeverRoughReturnNoGeometry() {
        let shapes: [Annotation.Shape] = [
            .number(center: CGPoint(x: 10, y: 10)),
            .text(CGRect(x: 0, y: 0, width: 40, height: 20), string: "hi"),
            .redaction(CGRect(x: 0, y: 0, width: 40, height: 20)),
        ]

        for shape in shapes {
            let annotation = Annotation(id: fixedID, shape: shape, style: .default)
            XCTAssertNil(RoughStroke.geometry(for: annotation, displayScale: 2, rendering: .rough))
            XCTAssertNil(RoughStroke.geometry(for: annotation, displayScale: 2, rendering: .crisp))
        }
    }

    // MARK: - Building blocks

    func testPassesRunThroughEveryPointOfAnArbitrarySequence() {
        // The Freehand seam: the same double pass over more than two points, hitting each exactly.
        let points = [CGPoint(x: 10, y: 10), CGPoint(x: 90.5, y: 40.25), CGPoint(x: 60, y: 120)]
        var random = RoughStroke.Random(seed: 87)

        let passes = RoughStroke.passes(through: points, amplitude: 4, random: &random)

        XCTAssertEqual(passes.count, 2)
        for pass in passes {
            XCTAssertEqual(pass.count, 3)
            XCTAssertEqual(pass[0], .move(to: points[0]))
            for (index, segment) in pass.dropFirst().enumerated() {
                guard case .cubic(_, _, let to) = segment else { return XCTFail("edges are cubics") }
                XCTAssertEqual(to, points[index + 1])
            }
        }
    }

    func testPassesOverFewerThanTwoPointsHaveNoStrokes() {
        var random = RoughStroke.Random(seed: 87)

        XCTAssertTrue(RoughStroke.passes(through: [], amplitude: 4, random: &random).isEmpty)
        XCTAssertTrue(RoughStroke.passes(through: [CGPoint(x: 1, y: 1)], amplitude: 4,
                                         random: &random).isEmpty)
    }

    func testAnUnanchoredEdgeEndIsJitteredWithinTheEffectiveAmplitude() {
        // Rectangle corners and arrowhead wing ends (#88, #89) drift; anchored ends never do.
        let a = CGPoint(x: 10, y: 10), b = CGPoint(x: 210, y: 10)
        var random = RoughStroke.Random(seed: 87)

        let edge = RoughStroke.edge(from: a, to: b, origin: a, amplitude: 4,
                                    anchorStart: false, anchorEnd: true, passFactor: 1,
                                    random: &random)

        XCTAssertEqual(edge.end, b)
        XCTAssertNotEqual(edge.start, a)
        XCTAssertLessThanOrEqual(abs(edge.start.x - a.x), 4)
        XCTAssertLessThanOrEqual(abs(edge.start.y - a.y), 4)
        XCTAssertEqual(edge.subpath, [.move(to: edge.start),
                                      .cubic(control1: edge.control1, control2: edge.control2, to: b)])
    }

    func testEveryEdgeConsumesTheSameNumberOfDrawsWhateverItsLength() {
        // Observable consequence: after a short edge and after a long edge the generator is in the
        // same place, so a following edge is unaffected by the first one's length.
        var afterShort = RoughStroke.Random(seed: 87)
        var afterLong = RoughStroke.Random(seed: 87)
        _ = RoughStroke.edge(from: .zero, to: CGPoint(x: 1, y: 0), origin: .zero, amplitude: 4,
                             anchorStart: true, anchorEnd: true, passFactor: 1, random: &afterShort)
        _ = RoughStroke.edge(from: .zero, to: CGPoint(x: 900, y: 0), origin: .zero, amplitude: 4,
                             anchorStart: true, anchorEnd: true, passFactor: 1, random: &afterLong)

        XCTAssertEqual(afterShort.next(), afterLong.next())
    }

    // MARK: - Helpers

    private let fixedID = Annotation.ID(UUID(uuidString: "00010203-0405-4607-8809-0A0B0C0D0E0F")!)

    private func makeLine(from start: CGPoint, to end: CGPoint, id: Annotation.ID? = nil) -> Annotation {
        Annotation(id: id ?? fixedID, shape: .line(start: start, end: end), style: .default)
    }

    private func makeArrow(from start: CGPoint, to end: CGPoint, id: Annotation.ID? = nil) -> Annotation {
        Annotation(id: id ?? fixedID, shape: .arrow(start: start, end: end), style: .default)
    }

    private func makeRectangle(_ rect: CGRect, id: Annotation.ID? = nil) -> Annotation {
        Annotation(id: id ?? fixedID, shape: .rectangle(rect), style: .default)
    }

    private func rough(_ annotation: Annotation, displayScale: CGFloat) -> RoughStroke.Geometry {
        RoughStroke.geometry(for: annotation, displayScale: displayScale, rendering: .rough)
            ?? RoughStroke.Geometry(fill: nil, strokes: [])
    }

    /// Every point of every stroke subpath, in order (end points and control points).
    private func allPoints(_ geometry: RoughStroke.Geometry) -> [CGPoint] {
        geometry.strokes.flatMap { points(of: $0) }
    }

    /// Every point of one subpath, in order (end points and control points).
    private func points(of subpath: RoughStroke.Subpath) -> [CGPoint] {
        subpath.flatMap { segment -> [CGPoint] in
            switch segment {
            case .move(let to), .line(let to): return [to]
            case .cubic(let control1, let control2, let to): return [control1, control2, to]
            case .close: return []
            }
        }
    }

    /// Only the cubic control points — where the wobble lives on an anchored edge.
    private func controlPoints(_ geometry: RoughStroke.Geometry) -> [CGPoint] {
        geometry.strokes.flatMap { $0 }.flatMap { segment -> [CGPoint] in
            if case .cubic(let control1, let control2, _) = segment { return [control1, control2] }
            return []
        }
    }
}
