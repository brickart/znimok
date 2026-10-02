import XCTest
import CoreGraphics

/// Unit tests for `RoughStroke`: the pure Core generator behind **Hand-Drawn Style** (ADR 0012).
/// The contract under test is the generator's output value — deterministic, seeded from the
/// annotation identity's UUID bytes, translation-invariant, smooth under resizing, and exact at a
/// Line's stored endpoints — never the internal sequence of random draws.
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

    private func rough(_ annotation: Annotation, displayScale: CGFloat) -> RoughStroke.Geometry {
        RoughStroke.geometry(for: annotation, displayScale: displayScale, rendering: .rough)
            ?? RoughStroke.Geometry(fill: nil, strokes: [])
    }

    /// Every point of every stroke subpath, in order (end points and control points).
    private func allPoints(_ geometry: RoughStroke.Geometry) -> [CGPoint] {
        geometry.strokes.flatMap { $0 }.flatMap { segment -> [CGPoint] in
            switch segment {
            case .move(let to), .line(let to): return [to]
            case .cubic(let control1, let control2, let to): return [control1, control2, to]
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
