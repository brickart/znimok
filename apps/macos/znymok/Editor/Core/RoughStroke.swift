import CoreGraphics
import Foundation

/// The rough-stroke generator behind **Hand-Drawn Style** (CONTEXT.md, ADR 0012): a pure function
/// from an annotation's identity and ideal geometry to the wobbly, double-pass stroke both
/// renderers draw. It is view-free Core (ADR 0004) and returns a plain value in image-pixel space
/// (ADR 0007) — never a drawing-framework path — so the canvas preview and the export flatten
/// consume the *same* value and agree by construction, mirroring how ADR 0008 shares the redaction
/// effect math rather than drawing code. The canvas only scales that value through its
/// `CanvasTransform`; roughness is never generated at canvas scale.
///
/// Roughness is paint only: hit-testing, the grab band, bounding boxes, handles and the **Shift
/// Constraints** keep using the ideal stored geometry.
///
/// Determinism: the random draws come from `Random`, a small fixed PRNG seeded from the bytes of
/// the annotation identity's UUID — never `hashValue` (randomised per process) and never the system
/// random generator. Nothing is stored and nothing is cached: the value is regenerated on every
/// draw.
enum RoughStroke {

    // MARK: - The value both renderers draw

    /// The single rough-or-crisp input both renderers take — the **Clean Style** seam. `.rough` is
    /// Hand-Drawn Style; `.crisp` returns the exact ideal geometry.
    enum Rendering: Equatable {
        case rough
        case crisp
    }

    /// One step of a subpath, in image-pixel space.
    enum Segment: Equatable {
        case move(to: CGPoint)
        case line(to: CGPoint)
        case cubic(control1: CGPoint, control2: CGPoint, to: CGPoint)
        /// Close the current contour back to its `.move`, so its last corner is joined rather
        /// than capped (the crisp Rectangle's and the crisp Ellipse's outlines).
        case close
    }

    /// A run of segments starting with a `.move`, painted in one operation. A further `.move`
    /// starts another contour of the same stroke (the crisp Arrow's shaft and "V" head).
    typealias Subpath = [Segment]

    /// What to paint for one annotation, in image-pixel space: an optional closed fill outline
    /// (painted first, implicitly closed by the renderer) and the stroke subpaths on top. Every
    /// stroke subpath is stroked separately — so two of them overlap as two coats of paint — with
    /// the caps and joins `line` names.
    struct Geometry: Equatable {
        /// The closed outline a fill follows — `nil` for shapes that have no interior (Line, Arrow).
        var fill: Subpath?
        /// The strokes, one subpath per pass (and per edge, for multi-edge shapes).
        var strokes: [Subpath]
        /// How the strokes' ends and corners are painted. Everything rough is `.round`.
        var line: LineStyle = .round
    }

    /// The caps and joins a geometry's strokes are painted with, in both renderers.
    enum LineStyle: Equatable {
        /// Round caps and round joins — every rough stroke, and the crisp Line and Arrow.
        case round
        /// Butt caps and miter joins — the square corners of the crisp Rectangle and the closed
        /// outline of the crisp Ellipse, exactly as they were painted before Hand-Drawn Style.
        case sharp
    }

    /// The axis-aligned box a fill outline describes, when it is exactly one: a `.move` and three
    /// `.line`s around a rectangle's corners (the crisp Rectangle's outline). Both renderers fill
    /// such an outline as a plain rect, exactly as the crisp **Rectangle Fill** has always been
    /// painted — a general path fill antialiases fractional edges differently. `nil` for any other
    /// outline, including every rough one.
    static func box(of outline: Subpath) -> CGRect? {
        guard outline.count == 4,
              case .move(let a) = outline[0], case .line(let b) = outline[1],
              case .line(let c) = outline[2], case .line(let d) = outline[3],
              a.y == b.y, b.x == c.x, c.y == d.y, d.x == a.x else { return nil }
        return CGRect(x: min(a.x, b.x), y: min(a.y, d.y),
                      width: abs(b.x - a.x), height: abs(d.y - a.y))
    }

    // MARK: - The look (prototype variant B, issue #76)

    /// Roughness amplitude in image pixels at display scale 1.
    static let baseAmplitude: CGFloat = 2
    /// An edge's effective amplitude is capped at this fraction of its length, so a tiny shape's
    /// wobble shrinks with it.
    static let lengthCap: CGFloat = 0.12
    /// Sideways bow of each pass, as a multiple of the effective amplitude.
    static let bow: CGFloat = 1.5
    /// Amplitude factor per pass: every edge is drawn twice, the second pass calmer.
    static let passFactors: [CGFloat] = [1, 0.6]
    /// Random draws consumed per edge — fixed, whatever the edge's length, so resizing a shape
    /// deforms it smoothly and never re-rolls it.
    static let drawsPerEdge = 12
    /// A Rectangle edge runs past each of its corners by a random 0 to this multiple of the edge's
    /// effective amplitude, so the corners overshoot like two pen strokes crossing.
    static let cornerOvershoot: CGFloat = 1.2
    /// Points per turn of a rough Ellipse, evenly spaced from a random start angle.
    static let ellipsePoints = 10
    /// Points an Ellipse's stroke runs past its own start, so it overlaps itself where a closed
    /// outline would meet — a hand-drawn circle never closes exactly.
    static let ellipseOverlap = 2
    /// An Ellipse's effective amplitude is capped at this fraction of its smaller radius, so a
    /// very small Ellipse stays recognisable.
    static let radiusCap: CGFloat = 0.25
    /// Radial jitter of each Ellipse point, as a multiple of the effective amplitude.
    static let radialJitter: CGFloat = 0.7
    /// Angular jitter of each Ellipse point, ± this many radians.
    static let angularJitter: CGFloat = 0.06
    /// Random draws consumed per pass of an Ellipse — the start angle, then an angle and a radius
    /// draw per point — fixed, whatever the Ellipse's size.
    static let drawsPerEllipsePass = 1 + (ellipsePoints + ellipseOverlap) * 2

    /// The roughness amplitude in image pixels for a capture at `displayScale`: 2 px × the display
    /// scale, so the wobble looks as strong on a retina capture as on a 1x one (the same density
    /// rule as `RedactionEffect.cellSize`). It does not depend on the stroke width.
    static func amplitude(displayScale: CGFloat) -> CGFloat {
        baseAmplitude * max(displayScale, 1)
    }

    // MARK: - Generator

    /// The geometry to paint for `annotation`, or `nil` when the shape does not render through this
    /// generator (the renderer then keeps its own drawing).
    static func geometry(for annotation: Annotation, displayScale: CGFloat,
                         rendering: Rendering) -> Geometry? {
        geometry(id: annotation.id, shape: annotation.shape, strokeWidth: annotation.style.strokeWidth,
                 displayScale: displayScale, rendering: rendering)
    }

    /// The generator proper — a pure function of the annotation identity, the shape's ideal
    /// geometry, the stroke width (the arrowhead size depends on it), the capture's display scale
    /// and the rough-or-crisp input.
    ///
    /// Returns `nil` for shapes that do not render through the generator: every rough shape — the
    /// **Line**, the **Arrow**, the Rectangle and the **Ellipse** — does; Text, the Number Marker
    /// and Redaction never do.
    static func geometry(id: Annotation.ID, shape: Annotation.Shape, strokeWidth: CGFloat,
                         displayScale: CGFloat, rendering: Rendering) -> Geometry? {
        switch shape {
        case .line(let start, let end):
            switch rendering {
            case .crisp:
                return Geometry(fill: nil, strokes: [[.move(to: start), .line(to: end)]])
            case .rough:
                var random = Random(seed: seed(for: id))
                return Geometry(fill: nil,
                                strokes: passes(through: [start, end],
                                                amplitude: amplitude(displayScale: displayScale),
                                                random: &random))
            }
        case .arrow(let start, let end):
            // The open "V" head comes from the existing arrowhead geometry, in image pixels at the
            // stored stroke width — so the head's size follows the stroke width exactly as before.
            let head = AnnotationGeometry.arrowheadMetrics(strokeWidth: strokeWidth)
            let (left, right) = AnnotationGeometry.arrowheadWings(from: start, to: end,
                                                                 length: head.length, width: head.width)
            switch rendering {
            case .crisp:
                // Shaft and V in ONE stroke, as the crisp Arrow has always been painted: stroked
                // together they are a single coverage (no doubled antialiasing or alpha where the
                // V crosses the shaft's end), and the V keeps one round join at the tip.
                return Geometry(fill: nil, strokes: [
                    [.move(to: start), .line(to: end),
                     .move(to: left), .line(to: end), .line(to: right)],
                ])
            case .rough:
                var random = Random(seed: seed(for: id))
                let amplitude = amplitude(displayScale: displayScale)
                // The shaft first, exactly like a Line (same draws, same order)…
                let shaft = passes(through: [start, end], amplitude: amplitude, random: &random)
                // …then the head: per pass, the left wing and the right wing.
                return Geometry(fill: nil,
                                strokes: shaft + arrowhead(wings: [left, right], tip: end, origin: start,
                                                           amplitude: amplitude, random: &random))
            }
        case .rectangle(let rect):
            // Clockwise on screen from the top-left corner (image space is y-down).
            let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                           CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
            switch rendering {
            case .crisp:
                // The ideal rectangle: one closed, miter-joined outline — square corners, exactly
                // as the crisp Rectangle has always been painted — and the same outline as the
                // **Rectangle Fill**.
                let outline: Subpath = [.move(to: corners[0]), .line(to: corners[1]),
                                        .line(to: corners[2]), .line(to: corners[3])]
                return Geometry(fill: outline, strokes: [outline + [.close]], line: .sharp)
            case .rough:
                var random = Random(seed: seed(for: id))
                return overshootingEdges(around: corners, origin: corners[0],
                                         amplitude: amplitude(displayScale: displayScale),
                                         random: &random)
            }
        case .ellipse(let rect):
            switch rendering {
            case .crisp:
                // The ideal ellipse: one closed outline of four quarter arcs, and the same outline
                // as its fill — exactly as the crisp Ellipse has always been painted.
                let outline = inscribedEllipse(in: rect)
                return Geometry(fill: outline, strokes: [outline + [.close]], line: .sharp)
            case .rough:
                var random = Random(seed: seed(for: id))
                return overlappingTurns(inscribedIn: rect,
                                        amplitude: amplitude(displayScale: displayScale),
                                        random: &random)
            }
        case .text, .number, .redaction:
            return nil
        }
    }

    /// The rough **Ellipse**: on every pass, `ellipsePoints` points around the ellipse inscribed in
    /// `rect`, evenly spaced from a random start angle, each jittered along the radius (by up to
    /// `radialJitter` × the effective amplitude) and around the turn (by ± `angularJitter` rad),
    /// joined by a Catmull-Rom curve. The stroke is left open and runs `ellipseOverlap` points past
    /// its start — those points are jittered on their own — so it overlaps itself where it closes,
    /// like a circle drawn by hand in one motion. One stroke subpath per pass.
    ///
    /// The fill outline is the *closed* curve through the first pass's `ellipsePoints` points, so
    /// the Ellipse's fill follows the rough outline the strokes paint on top of it.
    ///
    /// The effective amplitude is capped at `radiusCap` × the smaller radius, so a very small
    /// Ellipse's wobble shrinks with it and a zero-size one (the first drag frame) collapses to its
    /// point. The second pass calms the radial jitter only. The wobble is computed around the
    /// centre and then offset, so translating an Ellipse yields the identical path, offset. Every
    /// pass consumes `drawsPerEllipsePass` draws.
    static func overlappingTurns(inscribedIn rect: CGRect, amplitude: CGFloat,
                                 random: inout Random) -> Geometry {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2, ry = rect.height / 2
        let eff = min(amplitude, min(rx, ry) * radiusCap)
        func world(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + center.x, y: p.y + center.y) }
        func world(_ subpath: Subpath) -> Subpath {
            subpath.map { segment in
                switch segment {
                case .move(let to): return .move(to: world(to))
                case .line(let to): return .line(to: world(to))
                case .cubic(let control1, let control2, let to):
                    return .cubic(control1: world(control1), control2: world(control2), to: world(to))
                case .close: return .close
                }
            }
        }

        var strokes: [Subpath] = []
        var outline: Subpath?
        for (pass, factor) in passFactors.enumerated() {
            let phase = random.nextUnit() * 2 * .pi
            var points: [CGPoint] = []
            for index in 0..<(ellipsePoints + ellipseOverlap) {
                let angle = phase + 2 * .pi * CGFloat(index) / CGFloat(ellipsePoints)
                    + (random.nextUnit() * 2 - 1) * angularJitter
                let jitter = (random.nextUnit() * 2 - 1) * eff * factor * radialJitter
                points.append(CGPoint(x: (rx + jitter) * cos(angle), y: (ry + jitter) * sin(angle)))
            }
            strokes.append(world(catmullRom(through: points, closed: false)))
            if pass == 0 {
                outline = world(catmullRom(through: Array(points.prefix(ellipsePoints)), closed: true))
            }
        }
        return Geometry(fill: outline, strokes: strokes)
    }

    /// The ideal ellipse inscribed in `rect` as four cubic quarter arcs, starting at the middle of
    /// its right side and running towards its bottom (image space is y-down) — the very outline
    /// CoreGraphics builds for an ellipse, so the crisp Ellipse paints as it always has. The
    /// subpath ends back on its start; the renderer closes it.
    static func inscribedEllipse(in rect: CGRect) -> Subpath {
        // CoreGraphics' own circle constant (4/3 × (√2 − 1), to ten digits).
        let kappa: CGFloat = 0.5522847498
        // Centre ± radius rather than the rect's own edges: the same arithmetic as CoreGraphics, so
        // the points are bit-for-bit its points on fractional rects too.
        let rx = rect.width / 2, ry = rect.height / 2
        let cx = rect.minX + rx, cy = rect.minY + ry
        let dx = rx * kappa, dy = ry * kappa
        let right = CGPoint(x: cx + rx, y: cy), bottom = CGPoint(x: cx, y: cy + ry)
        let left = CGPoint(x: cx - rx, y: cy), top = CGPoint(x: cx, y: cy - ry)
        return [
            .move(to: right),
            .cubic(control1: CGPoint(x: right.x, y: cy + dy), control2: CGPoint(x: cx + dx, y: bottom.y),
                   to: bottom),
            .cubic(control1: CGPoint(x: cx - dx, y: bottom.y), control2: CGPoint(x: left.x, y: cy + dy),
                   to: left),
            .cubic(control1: CGPoint(x: left.x, y: cy - dy), control2: CGPoint(x: cx - dx, y: top.y),
                   to: top),
            .cubic(control1: CGPoint(x: cx + dx, y: top.y), control2: CGPoint(x: right.x, y: cy - dy),
                   to: right),
        ]
    }

    /// The rough closed polygon (the Rectangle): on every pass, each side is its own independent
    /// rough edge, one stroke subpath per edge in pass order. Corners overshoot — each edge end is
    /// extended along the edge by a random 0 to `cornerOvershoot` × the edge's effective amplitude
    /// — and the ends are jittered rather than pinned to the corner, so the strokes cross at the
    /// corners like pen strokes.
    ///
    /// The fill outline is the first pass: its edges in order, each one's end joined to the next
    /// one's start by a straight line (the renderer closes the last back to the first). The
    /// **Rectangle Fill** therefore follows the rough outline the strokes paint on top of it.
    ///
    /// Per edge the draws are the two overshoots, then the edge's own `drawsPerEdge`. The amplitude
    /// cap applies per edge, so a very small Rectangle's wobble and overshoot shrink with it, and a
    /// zero-size one (the first drag frame) collapses to its point.
    static func overshootingEdges(around corners: [CGPoint], origin: CGPoint, amplitude: CGFloat,
                                  random: inout Random) -> Geometry {
        var strokes: [Subpath] = []
        var outline: Subpath = []
        for (pass, factor) in passFactors.enumerated() {
            for index in corners.indices {
                let a = corners[index], b = corners[(index + 1) % corners.count]
                let before = random.nextUnit(), after = random.nextUnit()
                let dx = b.x - a.x, dy = b.y - a.y
                let length = (dx * dx + dy * dy).squareRoot()
                let u = length > 0 ? CGPoint(x: dx / length, y: dy / length) : .zero
                // The overshoot is not calmed on the second pass: both passes reach equally far.
                let reach = min(amplitude, length * lengthCap) * cornerOvershoot
                let rough = edge(from: CGPoint(x: a.x - u.x * before * reach, y: a.y - u.y * before * reach),
                                 to: CGPoint(x: b.x + u.x * after * reach, y: b.y + u.y * after * reach),
                                 origin: origin, amplitude: amplitude,
                                 anchorStart: false, anchorEnd: false, passFactor: factor,
                                 random: &random)
                strokes.append(rough.subpath)
                if pass == 0 {
                    outline.append(outline.isEmpty ? .move(to: rough.start) : .line(to: rough.start))
                    outline.append(.cubic(control1: rough.control1, control2: rough.control2,
                                          to: rough.end))
                }
            }
        }
        return Geometry(fill: outline.isEmpty ? nil : outline, strokes: strokes)
    }

    /// The rough open "V" arrowhead: on every pass, each wing is one rough edge from its wing point
    /// to the `tip`. The tip end is anchored, so every stroke of the head lands **exactly** on the
    /// stored end point and the Arrow never points at the wrong thing; only the wing ends drift.
    /// Each wing is its own stroke subpath, in pass order (pass 1 wings, then pass 2 wings).
    ///
    /// A zero-length Arrow has no direction, so its wings coincide with the tip and the head
    /// collapses to that point.
    static func arrowhead(wings: [CGPoint], tip: CGPoint, origin: CGPoint, amplitude: CGFloat,
                          random: inout Random) -> [Subpath] {
        var strokes: [Subpath] = []
        for factor in passFactors {
            for wing in wings {
                strokes.append(edge(from: wing, to: tip, origin: origin, amplitude: amplitude,
                                    anchorStart: false, anchorEnd: true, passFactor: factor,
                                    random: &random).subpath)
            }
        }
        return strokes
    }

    // MARK: - Building blocks (shared by every shape, and by Freehand later)

    /// The uniform Catmull-Rom curve through `points`, as one cubic per span: a smooth curve that
    /// passes exactly through every point. Open, it runs from the first point to the last (the end
    /// tangents use the end points themselves); `closed`, it also runs from the last point back to
    /// the first, ending exactly where it started. Fewer than two points have no span.
    static func catmullRom(through points: [CGPoint], closed: Bool) -> Subpath {
        let count = points.count
        guard let first = points.first, count > 1 else { return [] }
        func at(_ index: Int) -> CGPoint {
            closed ? points[(index + count) % count] : points[min(max(index, 0), count - 1)]
        }
        var subpath: Subpath = [.move(to: first)]
        for index in 0..<(closed ? count : count - 1) {
            let p0 = at(index - 1), p1 = at(index), p2 = at(index + 1), p3 = at(index + 2)
            subpath.append(.cubic(
                control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6),
                to: p2))
        }
        return subpath
    }

    /// The double pass over an open point sequence: one stroke subpath per pass, each running
    /// through every point in order with a rough edge between each consecutive pair. Every point
    /// of the sequence is hit **exactly** on every pass (the stored values are emitted untouched),
    /// so a Line starts and ends on its stored endpoints.
    ///
    /// A Line is the two-point case; a Freehand stroke (#78) is the same call on its smoothed
    /// points. Draws are consumed pass by pass, `drawsPerEdge` per edge. An empty or one-point
    /// sequence has no edges and returns no strokes.
    static func passes(through points: [CGPoint], amplitude: CGFloat,
                       random: inout Random) -> [Subpath] {
        guard let origin = points.first, points.count > 1 else { return [] }
        return passFactors.map { factor in
            var subpath: Subpath = [.move(to: origin)]
            for index in 1..<points.count {
                // Anchored at both ends, so the edge's own start/end are replaced by the stored
                // points — exact, with no round trip through the local frame.
                let rough = edge(from: points[index - 1], to: points[index], origin: origin,
                                 amplitude: amplitude, anchorStart: true, anchorEnd: true,
                                 passFactor: factor, random: &random)
                subpath.append(.cubic(control1: rough.control1, control2: rough.control2,
                                      to: points[index]))
            }
            return subpath
        }
    }

    /// One pass of one rough edge: a single cubic from `start` to `end`, bowed sideways, per the
    /// formula in issue #76.
    struct Edge: Equatable {
        var start: CGPoint
        var control1: CGPoint
        var control2: CGPoint
        var end: CGPoint

        /// The edge as a stand-alone subpath.
        var subpath: Subpath { [.move(to: start), .cubic(control1: control1, control2: control2, to: end)] }
    }

    /// Roughen the edge `a`→`b`. An anchored end lands exactly on its point; an unanchored end is
    /// jittered by up to the effective amplitude (Rectangle corners, arrowhead wing ends).
    ///
    /// - Always consumes exactly `drawsPerEdge` draws, and every draw's effect varies continuously
    ///   with the geometry, so resizing deforms the edge smoothly.
    /// - The wobble is computed relative to `origin` (the shape's own origin) and then offset, so
    ///   translating a shape yields the identical path, offset.
    /// - A zero-length edge (the first drag frame) collapses to its point: the effective amplitude
    ///   is capped at `lengthCap` × length, which goes to zero with it.
    static func edge(from a: CGPoint, to b: CGPoint, origin: CGPoint, amplitude: CGFloat,
                     anchorStart: Bool, anchorEnd: Bool, passFactor: CGFloat,
                     random: inout Random) -> Edge {
        var r: [CGFloat] = []
        r.reserveCapacity(drawsPerEdge)
        for _ in 0..<drawsPerEdge { r.append(random.nextUnit()) }
        func s(_ index: Int) -> CGFloat { r[index] * 2 - 1 }

        // Work in the shape's local frame so the result is translation-invariant.
        let la = CGPoint(x: a.x - origin.x, y: a.y - origin.y)
        let lb = CGPoint(x: b.x - origin.x, y: b.y - origin.y)
        let dx = lb.x - la.x, dy = lb.y - la.y
        let length = (dx * dx + dy * dy).squareRoot()
        let eff = min(amplitude, length * lengthCap) * passFactor
        let u = length > 0 ? CGPoint(x: dx / length, y: dy / length) : .zero
        let n = CGPoint(x: -u.y, y: u.x)

        let t1 = 0.25 + r[0] * 0.15
        let t2 = 0.60 + r[1] * 0.15
        let bend = bow * eff * s(2)
        let off1 = bend + s(3) * eff
        let off2 = bend + s(4) * eff

        func world(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + origin.x, y: p.y + origin.y) }
        let c1 = world(CGPoint(x: la.x + u.x * length * t1 + n.x * off1,
                               y: la.y + u.y * length * t1 + n.y * off1))
        let c2 = world(CGPoint(x: la.x + u.x * length * t2 + n.x * off2,
                               y: la.y + u.y * length * t2 + n.y * off2))
        let p0 = anchorStart ? a : world(CGPoint(x: la.x + s(8) * eff, y: la.y + s(9) * eff))
        let p3 = anchorEnd ? b : world(CGPoint(x: lb.x + s(10) * eff, y: lb.y + s(11) * eff))
        return Edge(start: p0, control1: c1, control2: c2, end: p3)
    }

    // MARK: - Seed and PRNG

    /// The seed for an annotation's roughness: 64-bit FNV-1a over the 16 bytes of the identity's
    /// UUID. Stable across launches and processes — deliberately *not* `hashValue`.
    static func seed(for id: Annotation.ID) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        withUnsafeBytes(of: id.raw.uuid) { bytes in
            for byte in bytes {
                hash ^= UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01b3
            }
        }
        return hash
    }

    /// SplitMix64 — a tiny, fixed, well-distributed PRNG. Its sequence for a given seed is part of
    /// every shape's look (ADR 0012): changing the algorithm re-rolls every existing annotation.
    struct Random {
        private var state: UInt64

        init(seed: UInt64) { state = seed }

        /// The next 64 random bits.
        mutating func next() -> UInt64 {
            state = state &+ 0x9e37_79b9_7f4a_7c15
            var z = state
            z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
            z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
            return z ^ (z >> 31)
        }

        /// The next draw in `0..<1`, from the top 53 bits.
        mutating func nextUnit() -> CGFloat {
            CGFloat(next() >> 11) * (1.0 / 9_007_199_254_740_992.0)
        }
    }
}
