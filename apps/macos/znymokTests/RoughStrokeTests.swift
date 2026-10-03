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
        // recomputed by an independent reimplementation of the formula in issue #76: the effective
        // amplitude `min(amp, length · 0.12) · k` comes from each side's true length and also sizes
        // the corner overshoot, so the second pass overshoots 0.6 as far.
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
            CGPoint(x: 84.73930737673547, y: 86.9455791940204),
            CGPoint(x: 12.910791469713567, y: 90.7778756780839),
            CGPoint(x: 21.724042728504866, y: 91.12202155678371),
            CGPoint(x: 27.612027933267036, y: 70.74634900919098),
            CGPoint(x: 23.26174111789674, y: 47.22487259735039),
            CGPoint(x: 23.81269793773708, y: 30.257219886071198),
            CGPoint(x: 17.303982369014353, y: 29.108386433055628),
            CGPoint(x: 84.32631871307143, y: 29.03068926350394),
            CGPoint(x: 167.67591191538443, y: 27.58926953812427),
            CGPoint(x: 222.85671289907148, y: 28.042290442436766),
            CGPoint(x: 220.93464437596475, y: 29.419118362561875),
            CGPoint(x: 220.57637652070008, y: 43.537361987996505),
            CGPoint(x: 223.2759485757043, y: 72.77042948374742),
            CGPoint(x: 218.32655613410432, y: 90.86042378444837),
            CGPoint(x: 220.1458874362768, y: 88.97481103133633),
            CGPoint(x: 163.97086483717746, y: 88.97347038657577),
            CGPoint(x: 97.4901263331186, y: 90.73505414329428),
            CGPoint(x: 16.96686128621966, y: 90.70334158562922),
            CGPoint(x: 19.58564943596842, y: 90.82396990269213),
            CGPoint(x: 17.513988985863246, y: 66.90546284274922),
            CGPoint(x: 18.321577020789697, y: 46.86196791797277),
            CGPoint(x: 22.390897526742148, y: 29.39312891583968),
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

    func testASmallRectanglesAmplitudeCapComesFromItsTrueSideLengths() {
        // Where the 12% cap applies (a 20 × 10 px Rectangle: 2.4 px and 1.2 px, not 4 px) it is
        // taken from the side's own length, not from the edge extended by its overshoot. Literal
        // values for the top edge on both passes, from the same independent reimplementation.
        let strokes = rough(makeRectangle(CGRect(x: 50, y: 100, width: 20, height: 10)), displayScale: 2).strokes

        XCTAssertEqual(strokes.count, 8)
        guard strokes.count == 8 else { return }
        let expected: [CGPoint] = [
            CGPoint(x: 50.40022710875431, y: 100.39699026587762),
            CGPoint(x: 57.184475902236436, y: 100.3101414201077),
            CGPoint(x: 63.37356514934236, y: 102.4051631913941),
            CGPoint(x: 70.03877055544885, y: 98.88609629010922),
            CGPoint(x: 48.38238942140862, y: 99.46503185983337),
            CGPoint(x: 56.419602528849076, y: 99.41841355810236),
            CGPoint(x: 65.30274633612413, y: 98.55356172287456),
            CGPoint(x: 71.71402773944288, y: 98.82537426546206),
        ]
        for (actual, wanted) in zip(points(of: strokes[0]) + points(of: strokes[4]), expected) {
            XCTAssertEqual(actual.x, wanted.x, accuracy: 1e-6)
            XCTAssertEqual(actual.y, wanted.y, accuracy: 1e-6)
        }
    }

    func testRectangleCornersOvershootAndAreNotPinned() {
        // Every edge end is pushed outwards along its edge by 0 to 1.2 × the effective amplitude
        // (the amplitude times the pass factor) and then jittered by up to the effective amplitude
        // — so no end sits on its corner, none falls short of it by more than the jitter, and none
        // runs away from it. The second pass is calmer in both: it reaches 0.6 as far.
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)
        let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
        let amplitude = RoughStroke.amplitude(displayScale: 2)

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
            let reach = jitter * RoughStroke.cornerOvershoot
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

    func testTheSecondPassOvershootsACornerSixTenthsAsFarAsTheFirst() {
        // Over many identities the furthest any second-pass end runs past its corner stays within
        // 0.6 × (1.2 + 1) × the amplitude — the first pass's bound times the pass factor — while
        // first-pass ends do run further than that.
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)
        let amplitude = RoughStroke.amplitude(displayScale: 2)
        let bound = amplitude * (RoughStroke.cornerOvershoot + 1)
        var furthest: [CGFloat] = [0, 0]

        for index in 0..<200 {
            let id = Annotation.ID(UUID(uuidString: String(format: "%08X-0405-4607-8809-0A0B0C0D0E0F", index))!)
            let strokes = rough(makeRectangle(rect, id: id), displayScale: 2).strokes
            guard strokes.count == 8, case .cubic(_, _, let firstEnd)? = strokes[0].last,
                  case .cubic(_, _, let secondEnd)? = strokes[4].last else {
                return XCTFail("a Rectangle has eight strokes of one cubic each")
            }
            furthest[0] = max(furthest[0], firstEnd.x - rect.maxX) // the top edge's end, past the corner
            furthest[1] = max(furthest[1], secondEnd.x - rect.maxX)
        }

        XCTAssertLessThanOrEqual(furthest[0], bound)
        XCTAssertGreaterThan(furthest[0], bound * 0.6)
        XCTAssertLessThanOrEqual(furthest[1], bound * 0.6 + 1e-9)
        XCTAssertGreaterThan(furthest[1], bound * 0.6 * 0.6)
    }

    func testARectangleReturnsAClosedFillOutlineFollowingItsFirstPass() {
        // The outline runs along the four first-pass edges in order — each a piece of the very
        // curve the stroke paints on top — joined corner to corner; the renderer closes it.
        let geometry = rough(makeRectangle(CGRect(x: 20, y: 30, width: 200, height: 60)), displayScale: 2)

        guard let outline = geometry.fill, geometry.strokes.count == 8, outline.count == 8 else {
            return XCTFail("a Rectangle has a fill outline of four pieces and eight strokes")
        }
        XCTAssertNil(geometry.fillBox)
        XCTAssertEqual(geometry.lineStyle, .round)
        var cursor = CGPoint.zero
        for (index, stroke) in geometry.strokes.prefix(4).enumerated() {
            guard let edge = edge(of: stroke) else { return XCTFail("an edge is a move and one cubic curve") }
            switch (index, outline[index * 2]) {
            case (0, .move(let to)), (1..., .line(let to)): cursor = to
            default: return XCTFail("the pieces are joined by straight lines")
            }
            guard case .cubic(let control1, let control2, let to) = outline[index * 2 + 1] else {
                return XCTFail("each piece is one cubic curve")
            }
            let piece = RoughStroke.Edge(start: cursor, control1: control1, control2: control2, end: to)
            // Every point of the piece lies on the stroke's own curve, well inside its two ends.
            for step in 0...20 {
                let p = piece.point(at: CGFloat(step) / 20)
                let nearest = (0...4000).map { sample -> CGFloat in
                    let q = edge.point(at: CGFloat(sample) / 4000)
                    return hypot(p.x - q.x, p.y - q.y)
                }.min() ?? .infinity
                XCTAssertLessThan(nearest, 0.05, "piece \(index) leaves its stroke")
            }
            XCTAssertGreaterThan(hypot(to.x - cursor.x, to.y - cursor.y), 40) // most of the side
        }
    }

    func testARectanglesFillOutlineLeavesOutTheOvershootTailsPastEachCorner() {
        // Where two first-pass strokes cross at a corner the outline turns from one onto the
        // other at their crossing: the joining line has no length, and the tails beyond it are not
        // part of the outline. Where they do not touch, the line bridges the gap between them.
        var crossings = 0, gaps = 0
        for index in 0..<50 {
            let id = Annotation.ID(UUID(uuidString: String(format: "%08X-0405-4607-8809-0A0B0C0D0E0F", index))!)
            let geometry = rough(makeRectangle(CGRect(x: 20, y: 30, width: 200, height: 60), id: id),
                                 displayScale: 2)
            guard let outline = geometry.fill, outline.count == 8 else { return XCTFail("four pieces") }
            let edges = geometry.strokes.prefix(4).compactMap(edge(of:))
            let ends = onCurvePoints(of: outline) // start 0, end 0, start 1, end 1, …
            let sides = [CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: -1, y: 0), CGPoint(x: 0, y: -1)]
            for corner in 0..<4 {
                let end = ends[corner * 2 + 1], start = ends[(corner * 2 + 2) % 8]
                let join = hypot(start.x - end.x, start.y - end.y)
                if join < 1e-6 { crossings += 1 } else { gaps += 1 }
                // A gap is at most the two ends' jitter wide: each falls short by up to 4 px.
                XCTAssertLessThanOrEqual(join, 4 * 2 * 2.0.squareRoot())
                // The piece ending here stops before its stroke's own (overshooting) end unless
                // that end is the short one, and never runs past it.
                XCTAssertLessThanOrEqual(end.x * sides[corner].x + end.y * sides[corner].y,
                                         edges[corner].end.x * sides[corner].x
                                            + edges[corner].end.y * sides[corner].y + 1e-9)
            }
        }
        XCTAssertGreaterThan(crossings, 60, "most corners are two strokes crossing")
        XCTAssertGreaterThan(gaps, 0, "some corners are left open by the jitter")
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

        XCTAssertEqual(crisp, RoughStroke.Geometry(fill: corners, fillBox: rect, strokes: [corners + [.close]],
                                                   lineStyle: .sharp))
    }

    func testOnlyTheCrispRectanglesFillIsCarriedAsABox() {
        // The crisp Rectangle's value says its fill is exactly its box (so both renderers fill it
        // as a plain rect, as before Hand-Drawn Style); no rough outline and no Ellipse does.
        let rect = CGRect(x: 20.25, y: 30.5, width: 200.1, height: 60.3)

        XCTAssertEqual(RoughStroke.geometry(for: makeRectangle(rect), displayScale: 2,
                                            rendering: .crisp)?.fillBox, rect)
        XCTAssertNil(rough(makeRectangle(rect), displayScale: 2).fillBox)
        XCTAssertNil(rough(makeEllipse(rect), displayScale: 2).fillBox)
        let crispEllipse = RoughStroke.geometry(for: makeEllipse(rect), displayScale: 2, rendering: .crisp)
        XCTAssertNotNil(crispEllipse?.fill)
        XCTAssertNil(crispEllipse?.fillBox)
    }

    // MARK: - The Ellipse (#90)

    func testTheSameEllipseGivesAnIdenticalValueOnRepeatedCalls() {
        let ellipse = makeEllipse(CGRect(x: 20, y: 30, width: 200, height: 60))

        let first = RoughStroke.geometry(for: ellipse, displayScale: 2, rendering: .rough)
        let second = RoughStroke.geometry(for: ellipse, displayScale: 2, rendering: .rough)

        XCTAssertNotNil(first)
        XCTAssertEqual(first, second)
    }

    func testAFixedIdentityGivesAnEllipseWithNoPerProcessRandomness() {
        // Literal values for a pinned UUID, from an independent reimplementation of the #76 formula
        // (FNV-1a 64 over the UUID bytes, SplitMix64, 10 + 2 jittered points per pass): the twelve
        // points each pass runs through, and the control points of two Catmull-Rom spans.
        let geometry = rough(makeEllipse(CGRect(x: 20, y: 30, width: 200, height: 60)), displayScale: 2)

        let expected: [[CGPoint]] = [[
            CGPoint(x: 145.730299926, y: 89.501286743), CGPoint(x: 91.948127152, y: 90.621207011),
            CGPoint(x: 41.124221412, y: 78.465328606), CGPoint(x: 18.406117786, y: 58.818615664),
            CGPoint(x: 39.605784467, y: 41.097479953), CGPoint(x: 92.503501418, y: 33.798367272),
            CGPoint(x: 150.396300481, y: 29.931078894), CGPoint(x: 203.213899267, y: 43.892355363),
            CGPoint(x: 219.085768806, y: 60.947428765), CGPoint(x: 200.211385549, y: 79.988570203),
            CGPoint(x: 149.275034396, y: 86.535453411), CGPoint(x: 92.808926560, y: 88.042410256),
        ], [
            CGPoint(x: 151.251501735, y: 30.631202960), CGPoint(x: 200.683763358, y: 41.415434718),
            CGPoint(x: 219.819665621, y: 59.055766736), CGPoint(x: 199.450911315, y: 77.638205221),
            CGPoint(x: 157.627883886, y: 87.922950149), CGPoint(x: 92.286268050, y: 87.467252747),
            CGPoint(x: 38.255184137, y: 77.357275739), CGPoint(x: 20.057765933, y: 62.652459954),
            CGPoint(x: 34.888650256, y: 44.933854800), CGPoint(x: 84.871422920, y: 31.386946469),
            CGPoint(x: 153.233016449, y: 31.016284813), CGPoint(x: 195.696694115, y: 40.904090998),
        ]]
        XCTAssertEqual(geometry.strokes.count, 2)
        for (stroke, wanted) in zip(geometry.strokes, expected) {
            let actual = onCurvePoints(of: stroke)
            XCTAssertEqual(actual.count, wanted.count)
            for (a, w) in zip(actual, wanted) {
                XCTAssertEqual(a.x, w.x, accuracy: 1e-6)
                XCTAssertEqual(a.y, w.y, accuracy: 1e-6)
            }
        }
        // The first span of the first pass's open stroke, and the span that closes the fill outline.
        guard let firstPass = geometry.strokes.first, firstPass.count > 1,
              case .cubic(let c1, let c2, _) = firstPass[1],
              case .cubic(let closing1, let closing2, _)? = geometry.fill?.last else {
            return XCTFail("an Ellipse is Catmull-Rom spans, with a fill outline")
        }
        let controls = [(c1, CGPoint(x: 136.766604464, y: 89.687940121)),
                        (c2, CGPoint(x: 109.382473571, y: 92.460533367)),
                        (closing1, CGPoint(x: 187.985474069, y: 84.747546533)),
                        (closing2, CGPoint(x: 163.774176325, y: 87.729180609))]
        for (actual, wanted) in controls {
            XCTAssertEqual(actual.x, wanted.x, accuracy: 1e-6)
            XCTAssertEqual(actual.y, wanted.y, accuracy: 1e-6)
        }
    }

    func testDifferentIdentitiesGiveDifferentEllipses() {
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)
        let one = makeEllipse(rect)
        let other = makeEllipse(rect, id: Annotation.ID(UUID(uuidString: "0F0E0D0C-0B0A-4908-8706-050403020100")!))

        XCTAssertNotEqual(rough(one, displayScale: 2), rough(other, displayScale: 2))
    }

    func testATranslatedEllipseGivesTheSamePathAndFillOutlineOffset() {
        let offset = CGVector(dx: 137.25, dy: -41.5)
        let ellipse = makeEllipse(CGRect(x: 20, y: 30, width: 200, height: 60))
        var moved = ellipse
        moved.shape = ellipse.shape.offset(by: offset)

        let before = rough(ellipse, displayScale: 2), after = rough(moved, displayScale: 2)
        let original = allPoints(before) + points(of: before.fill ?? [])
        let translated = allPoints(after) + points(of: after.fill ?? [])

        XCTAssertEqual(original.count, 2 * 34 + 31) // 2 strokes × (1 + 11 × 3) points, plus the outline
        XCTAssertEqual(original.count, translated.count)
        for (before, after) in zip(original, translated) {
            XCTAssertEqual(after.x, before.x + offset.dx, accuracy: 1e-9)
            XCTAssertEqual(after.y, before.y + offset.dy, accuracy: 1e-9)
        }
    }

    func testResizingAnEllipseDeformsItSmoothly() {
        // No popping: growing the Ellipse from zero size (the first drag frame) by about half a
        // pixel per step moves every path point — strokes and fill outline — by less than a pixel,
        // across the whole range, including through the sizes where the radius cap on the amplitude
        // stops applying.
        func points(step: Int) -> [CGPoint] {
            let geometry = rough(makeEllipse(CGRect(x: 20, y: 30, width: CGFloat(step) * 0.5,
                                                    height: CGFloat(step) * 0.2)), displayScale: 2)
            return allPoints(geometry) + self.points(of: geometry.fill ?? [])
        }
        var previous = points(step: 0)

        for step in 1...400 {
            let current = points(step: step)

            XCTAssertEqual(current.count, 99)
            XCTAssertEqual(current.count, previous.count)
            for (before, after) in zip(previous, current) {
                XCTAssertLessThan(hypot(after.x - before.x, after.y - before.y), 1,
                                  "a point jumped at step \(step)")
            }
            previous = current
        }
    }

    func testResizingAnEllipseByAnyHandleDeformsItSmoothly() {
        // Each corner handle in turn: the opposite corner stays put, and nothing pops although the
        // wobble is generated around the Ellipse's moving centre.
        let fixed = CGPoint(x: 240, y: 130)
        for direction in [CGVector(dx: -1, dy: -1), CGVector(dx: 1, dy: -1),
                          CGVector(dx: 1, dy: 1), CGVector(dx: -1, dy: 1)] {
            func points(step: Int) -> [CGPoint] {
                let dragged = CGPoint(x: fixed.x + direction.dx * CGFloat(step) * 0.5,
                                      y: fixed.y + direction.dy * CGFloat(step) * 0.2)
                let rect = CGRect(x: min(fixed.x, dragged.x), y: min(fixed.y, dragged.y),
                                  width: abs(dragged.x - fixed.x), height: abs(dragged.y - fixed.y))
                let geometry = rough(makeEllipse(rect), displayScale: 2)
                return allPoints(geometry) + self.points(of: geometry.fill ?? [])
            }
            var previous = points(step: 0)

            for step in 1...400 {
                let current = points(step: step)

                XCTAssertEqual(current.count, previous.count)
                for (before, after) in zip(previous, current) {
                    XCTAssertLessThan(hypot(after.x - before.x, after.y - before.y), 1,
                                      "a point jumped at step \(step), handle \(direction)")
                }
                previous = current
            }
        }
    }

    func testAZeroSizeEllipseCollapsesToItsPointWithoutNaN() {
        // The first drag frame.
        let point = CGPoint(x: 64, y: 48)

        let geometry = rough(makeEllipse(CGRect(origin: point, size: .zero)), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 2)
        let all = allPoints(geometry) + points(of: geometry.fill ?? [])
        XCTAssertEqual(all.count, 99)
        for p in all {
            XCTAssertEqual(p, point)
        }
    }

    func testAnEllipseIsOneOpenSelfOverlappingStrokeOnEachOfTwoPasses() {
        // Per pass: one stroke through 10 points around the ellipse plus two more past its start —
        // 11 Catmull-Rom spans, never closed — so the stroke overlaps itself where it would close.
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)
        let center = CGPoint(x: rect.midX, y: rect.midY)

        let geometry = rough(makeEllipse(rect), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 2) // the double pass
        XCTAssertEqual(geometry.lineStyle, .round)
        XCTAssertNotEqual(geometry.strokes.first, geometry.strokes.last) // independent draws per pass
        for stroke in geometry.strokes {
            XCTAssertEqual(stroke.count, 1 + RoughStroke.ellipsePoints + RoughStroke.ellipseOverlap - 1)
            guard case .move? = stroke.first else { return XCTFail("a stroke starts with a move") }
            for segment in stroke.dropFirst() {
                guard case .cubic = segment else { return XCTFail("a stroke is cubic spans, left open") }
            }
            let through = onCurvePoints(of: stroke)
            XCTAssertEqual(through.count, 12)
            guard through.count == 12 else { return }
            // Each point sits one tenth of a turn (± the angular jitter, twice) after the previous…
            func angle(_ p: CGPoint) -> CGFloat { atan2((p.y - center.y) / 30, (p.x - center.x) / 100) }
            for index in 1..<12 {
                var step = angle(through[index]) - angle(through[index - 1])
                step = step.truncatingRemainder(dividingBy: 2 * .pi)
                if step < 0 { step += 2 * .pi }
                XCTAssertEqual(step, 2 * .pi / 10, accuracy: 2 * RoughStroke.angularJitter + 0.05)
            }
            // …so the last two land back by the first two — past the start — but not on them: the
            // overlap is drawn again, not retraced, and the stroke does not end where it began.
            for (again, start) in [(through[10], through[0]), (through[11], through[1])] {
                XCTAssertNotEqual(again, start)
                XCTAssertLessThan(hypot(again.x - start.x, again.y - start.y), 20)
            }
            XCTAssertGreaterThan(hypot(through[11].x - through[0].x, through[11].y - through[0].y), 30)
        }
    }

    func testAnEllipsesPointsJitterWithinTheAmplitudeOfTheIdealEllipse() {
        // Radial jitter is 0.7 × the amplitude (4 px on a retina capture) on the first pass and 0.6
        // of that on the second: every point a pass runs through lies between the ideal ellipse
        // shrunk and grown by that much, and the first pass visibly leaves the ideal one.
        let rect = CGRect(x: 20, y: 30, width: 400, height: 300)
        let center = CGPoint(x: rect.midX, y: rect.midY)

        let strokes = rough(makeEllipse(rect), displayScale: 2).strokes

        XCTAssertEqual(strokes.count, 2)
        for (stroke, factor) in zip(strokes, RoughStroke.passFactors) {
            let jitter = 4 * RoughStroke.radialJitter * factor
            var wobbles = false
            for p in onCurvePoints(of: stroke) {
                func level(_ grow: CGFloat) -> CGFloat {
                    let x = (p.x - center.x) / (200 + grow), y = (p.y - center.y) / (150 + grow)
                    return x * x + y * y
                }
                XCTAssertLessThanOrEqual(level(jitter), 1 + 1e-9)
                XCTAssertGreaterThanOrEqual(level(-jitter), 1 - 1e-9)
                if abs(level(0) - 1) > 0.001 { wobbles = true }
            }
            XCTAssertTrue(wobbles, "the Ellipse should visibly wobble")
        }
    }

    func testAnEllipseReturnsAClosedFillOutlineThroughItsFirstPassTenPoints() {
        // The outline is the closed curve through the first pass's 10 points: it starts on the
        // stroke's start, runs through the same ten points and ends back exactly where it began.
        let geometry = rough(makeEllipse(CGRect(x: 20, y: 30, width: 200, height: 60)), displayScale: 2)

        guard let outline = geometry.fill, let firstPass = geometry.strokes.first else {
            return XCTFail("an Ellipse has a fill outline and strokes")
        }
        XCTAssertEqual(outline.count, 1 + RoughStroke.ellipsePoints)
        let through = onCurvePoints(of: outline)
        XCTAssertEqual(Array(through.prefix(10)), Array(onCurvePoints(of: firstPass).prefix(10)))
        XCTAssertEqual(through.count, 11)
        XCTAssertEqual(through.last, through.first) // closed: back on its own start
        // Away from where it closes, the outline is the very curve the first pass strokes.
        XCTAssertEqual(Array(outline[2...8]), Array(firstPass[2...8]))
    }

    func testAnEllipsesGeometryDoesNotDependOnItsFillOrStrokeWidth() {
        // The fill is the renderer's business (it paints the outline only when the style has a fill
        // colour); the amplitude does not scale with the stroke width.
        let plain = makeEllipse(CGRect(x: 20, y: 30, width: 200, height: 60))
        var styled = plain
        styled.style.fillColor = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
        styled.style.strokeWidth = 12

        XCTAssertEqual(rough(plain, displayScale: 2), rough(styled, displayScale: 2))
    }

    func testAVerySmallEllipseStaysRecognisable() {
        // The amplitude is capped at 25% of the smaller radius: on a 10 px circle the radial jitter
        // is at most 5 × 0.25 × 0.7 = 0.875 px, where the uncapped 4 px amplitude could push a point
        // 2.8 px — more than half the radius. Every point stays a ring around the centre.
        let rect = CGRect(x: 50, y: 100, width: 10, height: 10)
        let center = CGPoint(x: 55, y: 105)

        let geometry = rough(makeEllipse(rect), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 2)
        for stroke in geometry.strokes {
            for p in onCurvePoints(of: stroke) {
                let radius = hypot(p.x - center.x, p.y - center.y)
                XCTAssertGreaterThanOrEqual(radius, 5 - 0.875 - 1e-9)
                XCTAssertLessThanOrEqual(radius, 5 + 0.875 + 1e-9)
            }
        }
        // …and nothing, control points included, strays more than 2 px outside the bounding box.
        for p in allPoints(geometry) + points(of: geometry.fill ?? []) {
            XCTAssertTrue(rect.insetBy(dx: -2, dy: -2).contains(p), "\(p) strays from the small Ellipse")
        }
    }

    func testAnEllipsesWobbleDoublesBetweenDisplayScaleOneAndTwo() {
        // A large Ellipse (the radius cap is far away): each point's radial offset from the ideal
        // ellipse doubles exactly with the display scale. So the point half as far again from the
        // scale-2 one as the scale-1 one — `2 × atOne − atTwo` — is the unjittered point, on the
        // ideal ellipse itself.
        let rect = CGRect(x: 0, y: 100, width: 400, height: 300)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let ellipse = makeEllipse(rect)

        let atOne = rough(ellipse, displayScale: 1).strokes.flatMap { onCurvePoints(of: $0) }
        let atTwo = rough(ellipse, displayScale: 2).strokes.flatMap { onCurvePoints(of: $0) }

        XCTAssertEqual(atOne.count, 24)
        XCTAssertEqual(atTwo.count, 24)
        XCTAssertTrue(zip(atOne, atTwo).contains { hypot($1.x - $0.x, $1.y - $0.y) > 0.05 },
                      "the Ellipse should visibly wobble")
        for (one, two) in zip(atOne, atTwo) {
            let ideal = CGPoint(x: 2 * one.x - two.x, y: 2 * one.y - two.y)
            let x = (ideal.x - center.x) / 200, y = (ideal.y - center.y) / 150
            XCTAssertEqual(x * x + y * y, 1, accuracy: 1e-9)
        }
    }

    func testTheCrispInputReturnsTheEllipsesExactIdealGeometry() {
        // The ideal Ellipse is exactly the outline CoreGraphics builds for an ellipse in the stored
        // bounding rect — four quarter arcs, closed, painted with butt caps and miter joins as the
        // crisp Ellipse always was — and the same arcs as the fill outline.
        let rects = [CGRect(x: 20, y: 30, width: 200, height: 60),
                     CGRect(x: 20.1, y: 30.7, width: 200.2, height: 60.2),
                     CGRect(x: 10.3, y: 7.7, width: 33.1, height: 5.9),
                     CGRect(x: 1234.56, y: 0.001, width: 0.7, height: 987.654),
                     CGRect(x: 50, y: 40, width: 0, height: 0)]
            + (0..<200).map { step in // a sweep of awkward fractions
                let t = CGFloat(step)
                return CGRect(x: t * 7.31 + 0.1, y: t * 3.77 + 0.7, width: t * 1.913 + 0.3, height: t * 0.617)
            }

        for rect in rects {
            let crisp = RoughStroke.geometry(for: makeEllipse(rect), displayScale: 2, rendering: .crisp)

            var reference: RoughStroke.Subpath = []
            CGPath(ellipseIn: rect, transform: nil).applyWithBlock { element in
                let points = element.pointee.points
                switch element.pointee.type {
                case .moveToPoint: reference.append(.move(to: points[0]))
                case .addLineToPoint: reference.append(.line(to: points[0]))
                case .addCurveToPoint:
                    reference.append(.cubic(control1: points[0], control2: points[1], to: points[2]))
                case .closeSubpath: reference.append(.close)
                default: XCTFail("an ellipse is cubic arcs")
                }
            }
            XCTAssertEqual(reference.count, 6)
            XCTAssertEqual(crisp, RoughStroke.Geometry(fill: Array(reference.dropLast()),
                                                       strokes: [reference], lineStyle: .sharp), "\(rect)")
        }
    }

    func testTheInscribedEllipseIsFourQuarterArcsThroughTheMiddlesOfItsSides() {
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)

        let outline = RoughStroke.inscribedEllipse(in: rect)

        XCTAssertEqual(onCurvePoints(of: outline), [
            CGPoint(x: 220, y: 60), CGPoint(x: 120, y: 90), CGPoint(x: 20, y: 60),
            CGPoint(x: 120, y: 30), CGPoint(x: 220, y: 60),
        ])
    }

    func testEveryEllipseConsumesTheSameNumberOfDrawsWhateverItsSize() {
        // Observable consequence: after a tiny Ellipse and after a huge one the generator is in the
        // same place — two passes of `drawsPerEllipsePass` draws — so resizing never re-rolls.
        var afterSmall = RoughStroke.Random(seed: 90)
        var afterLarge = RoughStroke.Random(seed: 90)
        var counted = RoughStroke.Random(seed: 90)
        _ = RoughStroke.roughEllipse(inscribedIn: CGRect(x: 0, y: 0, width: 1, height: 0),
                                     amplitude: 4, random: &afterSmall)
        _ = RoughStroke.roughEllipse(inscribedIn: CGRect(x: 5, y: 5, width: 900, height: 700),
                                     amplitude: 4, random: &afterLarge)
        for _ in 0..<(2 * RoughStroke.drawsPerEllipsePass) { _ = counted.next() }

        XCTAssertEqual(RoughStroke.drawsPerEllipsePass, 25)
        let next = afterSmall.next()
        XCTAssertEqual(next, afterLarge.next())
        XCTAssertEqual(next, counted.next())
    }

    // MARK: - Catmull-Rom

    func testACatmullRomCurvePassesThroughEveryPointInOrder() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 5), CGPoint(x: 20, y: -5), CGPoint(x: 30, y: 0)]

        let open = RoughStroke.catmullRom(through: points, closed: false)
        let closed = RoughStroke.catmullRom(through: points, closed: true)

        XCTAssertEqual(onCurvePoints(of: open), points)
        XCTAssertEqual(open.count, 4) // a move and one cubic per span
        XCTAssertEqual(onCurvePoints(of: closed), points + [points[0]]) // back on its start
        XCTAssertEqual(closed.count, 5)
        // The tangent at an inner point is a sixth of the chord between its neighbours; at an open
        // end it is a sixth of the first span.
        XCTAssertEqual(open[1], .cubic(control1: CGPoint(x: 10.0 / 6, y: 5.0 / 6),
                                       control2: CGPoint(x: 10 - 20.0 / 6, y: 5 + 5.0 / 6),
                                       to: points[1]))
    }

    func testACatmullRomCurveThroughEvenlySpacedCollinearPointsIsStraight() {
        let collinear = (0...4).map { CGPoint(x: CGFloat($0) * 12, y: 7) }

        for p in points(of: RoughStroke.catmullRom(through: collinear, closed: false)) {
            XCTAssertEqual(p.y, 7)
        }
    }

    func testACatmullRomCurveOverFewerThanTwoPointsHasNoSpans() {
        XCTAssertTrue(RoughStroke.catmullRom(through: [], closed: false).isEmpty)
        XCTAssertTrue(RoughStroke.catmullRom(through: [CGPoint(x: 1, y: 1)], closed: true).isEmpty)
    }

    // MARK: - Amplitude

    func testAmplitudeIsTwoImagePixelsTimesTheDisplayScale() {
        XCTAssertEqual(RoughStroke.amplitude(displayScale: 1), 2)
        XCTAssertEqual(RoughStroke.amplitude(displayScale: 2), 4)
        XCTAssertEqual(RoughStroke.amplitude(displayScale: 3), 6)
        XCTAssertEqual(RoughStroke.amplitude(displayScale: 0.5), 1) // the rule has no floor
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

    // MARK: - Freehand (#78)

    func testTheSameFreehandIdentityAndGeometryGiveAnIdenticalValue() {
        let stroke = makeFreehand(scribble)

        let first = RoughStroke.geometry(for: stroke, displayScale: 2, rendering: .rough)
        let second = RoughStroke.geometry(for: stroke, displayScale: 2, rendering: .rough)

        XCTAssertNotNil(first)
        XCTAssertEqual(first, second)
    }

    func testARoughFreehandStrokeIsRoughenedFromItsSmoothedPathNotItsRawSamples() {
        // Smoothing first, roughness after: each pass is a curve through one pushed point per
        // point of the smoothed path — the stored samples *and* the Catmull-Rom points between
        // them — starting and ending exactly on the stored end points.
        let smoothed = Freehand.smoothed(scribble)
        XCTAssertGreaterThan(smoothed.count, scribble.count)

        let geometry = rough(makeFreehand(scribble), displayScale: 2)

        XCTAssertEqual(geometry.strokes.count, 2) // the double pass
        for pass in geometry.strokes {
            let onCurve = onCurvePoints(of: pass)
            XCTAssertEqual(onCurve.count, smoothed.count)
            XCTAssertEqual(onCurve.first, scribble.first)
            XCTAssertEqual(onCurve.last, scribble.last)
        }
        XCTAssertNotEqual(geometry.strokes[0], geometry.strokes[1]) // independent draws per pass
        XCTAssertEqual(geometry.lineStyle, .round)
    }

    func testARoughFreehandStrokeVisiblyWobbles() {
        // The regression this pins: roughening every few-pixel smoothed span on its own capped the
        // wobble at 12% of a span — a fraction of a pixel, invisible. A typical drag (40 samples
        // 10 px apart, ~400 px long, on a retina capture) must wobble by pixels, like a rough Line.
        let amplitude = RoughStroke.amplitude(displayScale: 2)
        for id in sampleIDs {
            let geometry = rough(makeFreehand(arc(spacing: 10), id: id), displayScale: 2)

            XCTAssertGreaterThan(maximumDeviation(of: geometry.strokes[0], from: arc(spacing: 10)),
                                 amplitude * 0.6, "pass 1 of \(id) is too flat")
            XCTAssertGreaterThan(maximumDeviation(of: geometry.strokes[1], from: arc(spacing: 10)),
                                 amplitude * 0.6 * RoughStroke.passFactors[1],
                                 "pass 2 of \(id) is too flat")
        }
    }

    func testTheTwoPassesOfARoughFreehandStrokePart() {
        // Interior points are not anchored, so the two coats separate visibly between the ends.
        for id in sampleIDs {
            let geometry = rough(makeFreehand(arc(spacing: 10), id: id), displayScale: 2)
            let first = onCurvePoints(of: geometry.strokes[0])
            let second = onCurvePoints(of: geometry.strokes[1])

            let parted = zip(first, second).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0
            XCTAssertGreaterThan(parted, 1.5, "the passes of \(id) never part")
        }
    }

    func testAFreehandStrokesWobbleDoesNotDependOnHowDenselyItWasSampled() {
        // A slow drag keeps a sample every few pixels, a fast one every ten or more: the same
        // stroke wobbles by pixels either way.
        let amplitude = RoughStroke.amplitude(displayScale: 2)
        for spacing: CGFloat in [3, 10, 25] {
            for id in sampleIDs {
                let stroke = arc(spacing: spacing)
                let geometry = rough(makeFreehand(stroke, id: id), displayScale: 2)

                XCTAssertGreaterThan(maximumDeviation(of: geometry.strokes[0], from: stroke),
                                     amplitude * 0.6, "\(id) is too flat at \(spacing) px spacing")
            }
        }
    }

    func testAFreehandStrokeHasNoFillOutline() {
        var style = Annotation.Style.default
        style.fillColor = .defaultAnnotation
        let stroke = Annotation(id: fixedID, shape: .freehand(points: scribble), style: style)

        XCTAssertNil(rough(stroke, displayScale: 2).fill)
        XCTAssertNil(RoughStroke.geometry(for: stroke, displayScale: 2, rendering: .crisp)?.fill)
    }

    func testATranslatedFreehandStrokeGivesTheSamePathOffset() {
        let offset = CGVector(dx: 137.25, dy: -42.5)
        let moved = makeFreehand(scribble.map { CGPoint(x: $0.x + offset.dx, y: $0.y + offset.dy) })

        let original = allPoints(rough(makeFreehand(scribble), displayScale: 2))
        let translated = allPoints(rough(moved, displayScale: 2))

        XCTAssertEqual(original.count, translated.count)
        for (before, after) in zip(original, translated) {
            XCTAssertEqual(after.x, before.x + offset.dx, accuracy: 1e-9)
            XCTAssertEqual(after.y, before.y + offset.dy, accuracy: 1e-9)
        }
    }

    func testResizingAFreehandStrokeDeformsItSmoothly() {
        // No popping: widening the box half a pixel at a time moves every path point by less than
        // a pixel, because the draw count depends only on how many points the stroke has.
        let box = Freehand.boundingRect(of: scribble)
        var previous = allPoints(rough(makeFreehand(scribble), displayScale: 2))

        for step in 1...200 {
            let wider = CGRect(x: box.minX, y: box.minY,
                               width: box.width + CGFloat(step) * 0.5, height: box.height)
            let current = allPoints(rough(makeFreehand(Freehand.scaled(scribble, from: box, to: wider)),
                                          displayScale: 2))

            XCTAssertEqual(current.count, previous.count)
            for (before, after) in zip(previous, current) {
                XCTAssertLessThan(hypot(after.x - before.x, after.y - before.y), 1,
                                  "a point jumped at step \(step)")
            }
            previous = current
        }
    }

    func testARoughFreehandStrokeStaysNearItsSmoothedPath() {
        // Roughness is paint near the ideal geometry: every pushed point within `bow` × the
        // amplitude of the smoothed path, and the curve through them barely further.
        let amplitude = RoughStroke.amplitude(displayScale: 2)
        for stroke in [scribble, arc(spacing: 10)] {
            let geometry = rough(makeFreehand(stroke), displayScale: 2)

            for point in geometry.strokes.flatMap(onCurvePoints(of:)) {
                XCTAssertLessThanOrEqual(Freehand.distance(from: point, toStroke: stroke),
                                         amplitude * RoughStroke.bow + 1e-9)
            }
            for pass in geometry.strokes {
                XCTAssertLessThanOrEqual(maximumDeviation(of: pass, from: stroke),
                                         amplitude * RoughStroke.bow + 1)
            }
        }
    }

    func testAFreehandStrokeWithFewerThanTwoPointsHasNoStrokesAndNoNaN() {
        for points in [[], [CGPoint(x: 5, y: 6)]] as [[CGPoint]] {
            let stroke = makeFreehand(points)
            XCTAssertEqual(rough(stroke, displayScale: 2).strokes, [])
            XCTAssertEqual(RoughStroke.geometry(for: stroke, displayScale: 2, rendering: .crisp)?.strokes, [])
        }
    }

    func testTheCrispInputReturnsTheFreehandStrokesSmoothCurve() {
        // Clean Style: the ideal geometry is the Catmull-Rom curve through the stored points,
        // unroughened, in one round-capped stroke.
        let crisp = RoughStroke.geometry(for: makeFreehand(scribble), displayScale: 2, rendering: .crisp)

        XCTAssertEqual(crisp, RoughStroke.Geometry(fill: nil,
                                                   strokes: [RoughStroke.catmullRom(through: scribble,
                                                                                    closed: false)]))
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
        // The same double pass over more than two points, hitting each exactly.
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

    func testTheEffectiveAmplitudeIsCappedByTheEdgeLengthAndCalmedByThePassFactor() {
        // The spec's `eff = min(amp, length · 0.12) · k`.
        XCTAssertEqual(RoughStroke.effectiveAmplitude(4, edgeLength: 200, passFactor: 1), 4)
        XCTAssertEqual(RoughStroke.effectiveAmplitude(4, edgeLength: 200, passFactor: 0.6), 2.4, accuracy: 1e-12)
        XCTAssertEqual(RoughStroke.effectiveAmplitude(4, edgeLength: 10, passFactor: 1), 1.2, accuracy: 1e-12)
        XCTAssertEqual(RoughStroke.effectiveAmplitude(4, edgeLength: 10, passFactor: 0.6), 0.72, accuracy: 1e-12)
        XCTAssertEqual(RoughStroke.effectiveAmplitude(4, edgeLength: 0, passFactor: 1), 0)
    }

    func testAnEdgeGivenItsEffectiveAmplitudeIsTheSameEdge() {
        // The two entry points agree: working the effective amplitude out from the edge's own
        // length, or being handed it.
        let a = CGPoint(x: 10, y: 10), b = CGPoint(x: 40, y: 50) // 50 px long
        var one = RoughStroke.Random(seed: 87), other = RoughStroke.Random(seed: 87)

        let worked = RoughStroke.edge(from: a, to: b, origin: a, amplitude: 4, anchorStart: false,
                                      anchorEnd: false, passFactor: 0.6, random: &one)
        let handed = RoughStroke.edge(from: a, to: b, origin: a, effectiveAmplitude: 2.4,
                                      anchorStart: false, anchorEnd: false, random: &other)

        XCTAssertEqual(worked.start.x, handed.start.x, accuracy: 1e-12)
        XCTAssertEqual(worked.control1.y, handed.control1.y, accuracy: 1e-12)
        XCTAssertEqual(worked.control2.x, handed.control2.x, accuracy: 1e-12)
        XCTAssertEqual(worked.end.y, handed.end.y, accuracy: 1e-12)
        XCTAssertEqual(one.next(), other.next())
    }

    func testAPieceOfAnEdgeIsTheSameCurveCut() {
        let edge = RoughStroke.Edge(start: CGPoint(x: 0, y: 0), control1: CGPoint(x: 30, y: 12),
                                    control2: CGPoint(x: 70, y: -9), end: CGPoint(x: 100, y: 3))

        XCTAssertEqual(edge.piece(from: 0, to: 1), edge)
        XCTAssertEqual(edge.point(at: 0), edge.start)
        XCTAssertEqual(edge.point(at: 1), edge.end)
        let piece = edge.piece(from: 0.2, to: 0.9)
        for step in 0...10 {
            let t = CGFloat(step) / 10
            let onPiece = piece.point(at: t), onEdge = edge.point(at: 0.2 + 0.7 * t)
            XCTAssertEqual(onPiece.x, onEdge.x, accuracy: 1e-9)
            XCTAssertEqual(onPiece.y, onEdge.y, accuracy: 1e-9)
        }
    }

    func testAnEdgesLevelParameterIsWhereItPassesAPointAlongItsSide() {
        let edge = RoughStroke.Edge(start: CGPoint(x: 0, y: 0), control1: CGPoint(x: 30, y: 12),
                                    control2: CGPoint(x: 70, y: -9), end: CGPoint(x: 100, y: 3))
        let side = CGPoint(x: 1, y: 0)

        let level = edge.parameter(levelWith: CGPoint(x: 80, y: 500), along: side, in: 0.5...1)

        XCTAssertEqual(edge.point(at: level).x, 80, accuracy: 1e-9)
        // Clamped where the curve is never level with the point inside the range…
        XCTAssertEqual(edge.parameter(levelWith: CGPoint(x: 140, y: 0), along: side, in: 0.5...1), 1)
        XCTAssertEqual(edge.parameter(levelWith: CGPoint(x: 10, y: 0), along: side, in: 0.5...1), 0.5)
        // …and a zero-length edge has no direction.
        XCTAssertEqual(edge.parameter(levelWith: CGPoint(x: 80, y: 0), along: .zero, in: 0...0.5), 0)
    }

    func testMappingASegmentTransformsEveryPointAndKeepsItsKind() {
        func shifted(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * 2, y: p.y + 1) }
        let subpath: RoughStroke.Subpath = [
            .move(to: CGPoint(x: 1, y: 2)), .line(to: CGPoint(x: 3, y: 4)),
            .cubic(control1: CGPoint(x: 5, y: 6), control2: CGPoint(x: 7, y: 8), to: CGPoint(x: 9, y: 10)),
            .close,
        ]

        XCTAssertEqual(subpath.map { $0.mapped(shifted) }, [
            .move(to: CGPoint(x: 2, y: 3)), .line(to: CGPoint(x: 6, y: 5)),
            .cubic(control1: CGPoint(x: 10, y: 7), control2: CGPoint(x: 14, y: 9), to: CGPoint(x: 18, y: 11)),
            .close,
        ])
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

    private func makeEllipse(_ rect: CGRect, id: Annotation.ID? = nil) -> Annotation {
        Annotation(id: id ?? fixedID, shape: .ellipse(rect), style: .default)
    }

    private func makeFreehand(_ points: [CGPoint], id: Annotation.ID? = nil) -> Annotation {
        Annotation(id: id ?? fixedID, shape: .freehand(points: points), style: .default)
    }

    /// A wandering Freehand stroke with uneven spacing, as a drag would sample it.
    private let scribble: [CGPoint] = [
        CGPoint(x: 20, y: 40), CGPoint(x: 34, y: 31), CGPoint(x: 52, y: 30), CGPoint(x: 61, y: 47),
        CGPoint(x: 58, y: 70), CGPoint(x: 80, y: 86), CGPoint(x: 120, y: 74), CGPoint(x: 131, y: 52),
    ]

    /// A typical Freehand drag: a gentle ~400 px arc, sampled every `spacing` pixels.
    private func arc(spacing: CGFloat) -> [CGPoint] {
        let radius: CGFloat = 600, sweep: CGFloat = 400 / 600
        let count = Int((400 / spacing).rounded()) + 1
        return (0..<count).map { index in
            let angle = -sweep / 2 + sweep * CGFloat(index) / CGFloat(count - 1)
            return CGPoint(x: 300 + radius * sin(angle), y: 700 - radius * cos(angle))
        }
    }

    /// A handful of fixed identities, so a property is checked across several rolls.
    private let sampleIDs: [Annotation.ID] = (0..<8).map { index in
        Annotation.ID(UUID(uuidString: String(format: "%08X-0405-4607-8809-0A0B0C0D0E0F", index * 7919))!)
    }

    /// The farthest the painted curve of `subpath` strays from the smoothed path through
    /// `stroke`, sampled ten times along every cubic.
    private func maximumDeviation(of subpath: RoughStroke.Subpath, from stroke: [CGPoint]) -> CGFloat {
        var start = CGPoint.zero, farthest: CGFloat = 0
        for segment in subpath {
            switch segment {
            case .move(let to), .line(let to):
                start = to
            case .cubic(let control1, let control2, let to):
                let curve = RoughStroke.Edge(start: start, control1: control1, control2: control2, end: to)
                for step in 0...10 {
                    let point = curve.point(at: CGFloat(step) / 10)
                    farthest = max(farthest, Freehand.distance(from: point, toStroke: stroke))
                }
                start = to
            case .close:
                break
            }
        }
        return farthest
    }

    private func rough(_ annotation: Annotation, displayScale: CGFloat) -> RoughStroke.Geometry {
        RoughStroke.geometry(for: annotation, displayScale: displayScale, rendering: .rough)
            ?? RoughStroke.Geometry(fill: nil, strokes: [])
    }

    /// A stroke subpath that is a move and one cubic, as the rough edge it paints.
    private func edge(of stroke: RoughStroke.Subpath) -> RoughStroke.Edge? {
        guard stroke.count == 2, case .move(let start) = stroke[0],
              case .cubic(let control1, let control2, let end) = stroke[1] else { return nil }
        return RoughStroke.Edge(start: start, control1: control1, control2: control2, end: end)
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

    /// Only the points one subpath runs through — its start and each segment's end, no control points.
    private func onCurvePoints(of subpath: RoughStroke.Subpath) -> [CGPoint] {
        subpath.compactMap { segment -> CGPoint? in
            switch segment {
            case .move(let to), .line(let to), .cubic(_, _, let to): return to
            case .close: return nil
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
