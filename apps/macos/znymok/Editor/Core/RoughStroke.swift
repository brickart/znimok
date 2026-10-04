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
    /// Hand-Drawn Style; `.crisp` returns the exact ideal geometry. `AnnotationFont` picks the text
    /// face from the same value, so strokes and font always switch together.
    enum Rendering: Equatable {
        case rough
        case crisp

        /// The rendering the **Clean Style** preference selects: crisp when it is on, rough
        /// (Hand-Drawn Style, the default) when it is off.
        init(cleanStyle: Bool) {
            self = cleanStyle ? .crisp : .rough
        }
    }

    /// One step of a subpath, in image-pixel space.
    enum Segment: Equatable {
        case move(to: CGPoint)
        case line(to: CGPoint)
        case cubic(control1: CGPoint, control2: CGPoint, to: CGPoint)
        /// Close the current contour back to its `.move`, so its last corner is joined rather
        /// than capped (the crisp Rectangle's and the crisp Ellipse's outlines).
        case close

        /// The same step with every point passed through `transform` — how the generator offsets
        /// a shape's local wobble to its place and how the canvas scales image pixels to canvas
        /// points.
        func mapped(_ transform: (CGPoint) -> CGPoint) -> Segment {
            switch self {
            case .move(let to): return .move(to: transform(to))
            case .line(let to): return .line(to: transform(to))
            case .cubic(let control1, let control2, let to):
                return .cubic(control1: transform(control1), control2: transform(control2),
                              to: transform(to))
            case .close: return .close
            }
        }
    }

    /// A run of segments starting with a `.move`, painted in one operation. A further `.move`
    /// starts another contour of the same stroke (the crisp Arrow's shaft and "V" head).
    typealias Subpath = [Segment]

    /// What to paint for one annotation, in image-pixel space: an optional closed fill outline
    /// (painted first, implicitly closed by the renderer) and the stroke subpaths on top. Every
    /// stroke subpath is stroked separately — so two of them overlap as two coats of paint — with
    /// the caps and joins `lineStyle` names.
    struct Geometry: Equatable {
        /// The closed outline a fill follows — `nil` for shapes that have no interior (Line,
        /// Arrow, Freehand).
        var fill: Subpath?
        /// The axis-aligned box `fill` describes, when it is exactly one — only the crisp
        /// Rectangle's. Both renderers fill it as a plain rect, exactly as the crisp **Rectangle
        /// Fill** was painted before Hand-Drawn Style: a general path fill antialiases fractional
        /// edges differently. `nil` for every other outline, including every rough one.
        var fillBox: CGRect? = nil
        /// The strokes, one subpath per pass (and per edge, for multi-edge shapes).
        var strokes: [Subpath]
        /// How the strokes' ends and corners are painted. Everything rough is `.round`.
        var lineStyle: LineStyle = .round
    }

    /// The caps and joins a geometry's strokes are painted with, in both renderers.
    enum LineStyle: Equatable {
        /// Round caps and round joins — every rough stroke, and the crisp Line, Arrow and Freehand.
        case round
        /// Butt caps and miter joins — the square corners of the crisp Rectangle and the closed
        /// outline of the crisp Ellipse, exactly as they were painted before Hand-Drawn Style.
        case sharp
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
    /// Where an edge's two control points sit along it, as fractions of its length: each at its
    /// base fraction plus a random 0 to `controlSpread`.
    static let firstControlBase: CGFloat = 0.25
    static let secondControlBase: CGFloat = 0.60
    static let controlSpread: CGFloat = 0.15
    /// A Rectangle edge runs past each of its corners by a random 0 to this multiple of the edge's
    /// effective amplitude, so the corners overshoot like two pen strokes crossing.
    static let cornerOvershoot: CGFloat = 1.2
    /// Stored spans of a **Freehand** stroke per bow: the stroke bows once per this many spans
    /// between its stored points, at least once. A count of stored points, never a length, so
    /// moving or resizing the stroke never changes how many draws it consumes.
    static let freehandSpansPerBow = 12
    /// The smallest bow of a rough Freehand stroke, as a fraction of its largest (`bow` × the
    /// effective amplitude), so every bow is visible.
    static let freehandBowFloor: CGFloat = 0.5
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
    /// scale, so the wobble looks as strong on a retina capture as on a 1x one. It does not depend
    /// on the stroke width.
    static func amplitude(displayScale: CGFloat) -> CGFloat {
        baseAmplitude * displayScale
    }

    /// The effective amplitude of one pass of an edge `edgeLength` long — the spec's
    /// `eff = min(amp, length · 0.12) · k`: the amplitude, capped at `lengthCap` × the length (so
    /// it goes to zero with the edge), times the pass factor.
    static func effectiveAmplitude(_ amplitude: CGFloat, edgeLength: CGFloat,
                                   passFactor: CGFloat) -> CGFloat {
        min(amplitude, edgeLength * lengthCap) * passFactor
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
    /// Returns `nil` for shapes that do not render through the generator: the **Line**, the
    /// **Arrow**, the Rectangle, the **Ellipse** and **Freehand** do; Text, the Number Marker and
    /// Redaction never do.
    static func geometry(id: Annotation.ID, shape: Annotation.Shape, strokeWidth: CGFloat,
                         displayScale: CGFloat, rendering: Rendering) -> Geometry? {
        switch rendering {
        case .crisp:
            return crispGeometry(of: shape, strokeWidth: strokeWidth)
        case .rough:
            var random = Random(seed: seed(for: id))
            return roughGeometry(of: shape, strokeWidth: strokeWidth,
                                 amplitude: amplitude(displayScale: displayScale), random: &random)
        }
    }

    /// The exact ideal geometry, painted exactly as each shape was before Hand-Drawn Style.
    private static func crispGeometry(of shape: Annotation.Shape, strokeWidth: CGFloat) -> Geometry? {
        switch shape {
        case .line(let start, let end):
            return Geometry(fill: nil, strokes: [[.move(to: start), .line(to: end)]])
        case .arrow(let start, let end):
            // Shaft and V in ONE stroke, as the crisp Arrow has always been painted: stroked
            // together they are a single coverage (no doubled antialiasing or alpha where the V
            // crosses the shaft's end), and the V keeps one round join at the tip.
            let (left, right) = arrowheadWings(from: start, to: end, strokeWidth: strokeWidth)
            return Geometry(fill: nil, strokes: [
                [.move(to: start), .line(to: end),
                 .move(to: left), .line(to: end), .line(to: right)],
            ])
        case .rectangle(let rect):
            // The ideal rectangle: one closed, miter-joined outline — square corners, exactly as
            // the crisp Rectangle has always been painted — and the same outline as the
            // **Rectangle Fill**, which is filled as the plain box it is.
            let corners = cornerPoints(of: rect)
            let outline: Subpath = [.move(to: corners[0]), .line(to: corners[1]),
                                    .line(to: corners[2]), .line(to: corners[3])]
            return Geometry(fill: outline, fillBox: rect, strokes: [outline + [.close]],
                            lineStyle: .sharp)
        case .ellipse(let rect):
            // The ideal ellipse: one closed outline of four quarter arcs, and the same outline as
            // its fill — exactly as the crisp Ellipse has always been painted.
            let outline = inscribedEllipse(in: rect)
            return Geometry(fill: outline, strokes: [outline + [.close]], lineStyle: .sharp)
        case .freehand(let points):
            // The ideal stroke: the smooth Catmull-Rom curve through the stored points,
            // unroughened, in one round-capped stroke. A stroke of fewer than two points has no curve.
            let curve = catmullRom(through: points, closed: false)
            return Geometry(fill: nil, strokes: curve.isEmpty ? [] : [curve])
        case .text, .number, .redaction:
            return nil
        }
    }

    /// Hand-Drawn Style: every shape's draws come from the one `random`, seeded from its identity.
    private static func roughGeometry(of shape: Annotation.Shape, strokeWidth: CGFloat,
                                      amplitude: CGFloat, random: inout Random) -> Geometry? {
        switch shape {
        case .line(let start, let end):
            return Geometry(fill: nil,
                            strokes: passes(through: [start, end], amplitude: amplitude, random: &random))
        case .arrow(let start, let end):
            // The shaft first, exactly like a Line (same draws, same order)…
            let shaft = passes(through: [start, end], amplitude: amplitude, random: &random)
            // …then the head: per pass, the left wing and the right wing.
            let (left, right) = arrowheadWings(from: start, to: end, strokeWidth: strokeWidth)
            return Geometry(fill: nil,
                            strokes: shaft + arrowhead(wings: [left, right], tip: end, origin: start,
                                                       amplitude: amplitude, random: &random))
        case .rectangle(let rect):
            return roughRectangle(rect, amplitude: amplitude, random: &random)
        case .ellipse(let rect):
            return roughEllipse(inscribedIn: rect, amplitude: amplitude, random: &random)
        case .freehand(let points):
            return Geometry(fill: nil,
                            strokes: roughFreehand(points, amplitude: amplitude, random: &random))
        case .text, .number, .redaction:
            return nil
        }
    }

    /// The wing points of an Arrow's open "V" head, from the existing arrowhead geometry, in image
    /// pixels at the stored stroke width — so the head's size follows the stroke width exactly as
    /// it did before Hand-Drawn Style.
    private static func arrowheadWings(from start: CGPoint, to end: CGPoint,
                                       strokeWidth: CGFloat) -> (CGPoint, CGPoint) {
        let head = AnnotationGeometry.arrowheadMetrics(strokeWidth: strokeWidth)
        return AnnotationGeometry.arrowheadWings(from: start, to: end,
                                                 length: head.length, width: head.width)
    }

    /// A Rectangle's corners, clockwise on screen from the top-left (image space is y-down).
    private static func cornerPoints(of rect: CGRect) -> [CGPoint] {
        [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
         CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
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
    static func roughEllipse(inscribedIn rect: CGRect, amplitude: CGFloat,
                             random: inout Random) -> Geometry {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2, ry = rect.height / 2
        let effective = min(amplitude, min(rx, ry) * radiusCap)
        func placed(_ subpath: Subpath) -> Subpath {
            subpath.map { segment in segment.mapped { offset($0, by: center) } }
        }

        var strokes: [Subpath] = []
        var outline: Subpath?
        for (pass, factor) in passFactors.enumerated() {
            let phase = random.nextUnit() * 2 * .pi
            var points: [CGPoint] = []
            for index in 0..<(ellipsePoints + ellipseOverlap) {
                let angle = phase + 2 * .pi * CGFloat(index) / CGFloat(ellipsePoints)
                    + (random.nextUnit() * 2 - 1) * angularJitter
                let jitter = (random.nextUnit() * 2 - 1) * effective * factor * radialJitter
                points.append(CGPoint(x: (rx + jitter) * cos(angle), y: (ry + jitter) * sin(angle)))
            }
            strokes.append(placed(catmullRom(through: points, closed: false)))
            if pass == 0 {
                outline = placed(catmullRom(through: Array(points.prefix(ellipsePoints)), closed: true))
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

    /// The rough **Rectangle**: on every pass, each side is its own independent rough edge, one
    /// stroke subpath per edge in pass order (top, right, bottom, left). Corners overshoot — each
    /// edge end is extended along the edge by a random 0 to `cornerOvershoot` × the edge's
    /// effective amplitude — and the ends are jittered rather than pinned to the corner, so the
    /// strokes cross at the corners like pen strokes.
    ///
    /// The effective amplitude is the spec's `min(amp, length · 0.12) · k`, taken from the side's
    /// true (un-extended) length: it sizes the overshoot as well as the wobble, so the second
    /// pass's overshoot is calmer too, a very small Rectangle's wobble and overshoot shrink with
    /// it, and a zero-size one (the first drag frame) collapses to its point.
    ///
    /// Per edge the draws are the two overshoots, then the edge's own `drawsPerEdge`. The wobble is
    /// computed relative to the top-left corner and then offset. The **Rectangle Fill** outline is
    /// `fillOutline(following:along:)` over the first pass.
    static func roughRectangle(_ rect: CGRect, amplitude: CGFloat, random: inout Random) -> Geometry {
        let corners = cornerPoints(of: rect)
        var strokes: [Subpath] = []
        var firstPass: [Edge] = []
        var sides: [CGPoint] = []
        for (pass, factor) in passFactors.enumerated() {
            for index in corners.indices {
                let a = corners[index], b = corners[(index + 1) % corners.count]
                let before = random.nextUnit(), after = random.nextUnit()
                let side = direction(from: a, to: b)
                let effective = effectiveAmplitude(amplitude, edgeLength: side.length, passFactor: factor)
                let reach = effective * cornerOvershoot
                let rough = edge(from: CGPoint(x: a.x - side.unit.x * before * reach,
                                               y: a.y - side.unit.y * before * reach),
                                 to: CGPoint(x: b.x + side.unit.x * after * reach,
                                             y: b.y + side.unit.y * after * reach),
                                 origin: corners[0], effectiveAmplitude: effective,
                                 anchorStart: false, anchorEnd: false, random: &random)
                strokes.append(rough.subpath)
                if pass == 0 {
                    firstPass.append(rough)
                    sides.append(side.unit)
                }
            }
        }
        return Geometry(fill: fillOutline(following: firstPass, along: sides), strokes: strokes)
    }

    /// Fixed-point rounds used to find where two consecutive edges meet, and bisection steps per
    /// round — fixed counts, so the result is a continuous function of the geometry.
    static let meetingRounds = 6
    static let bisectionSteps = 50

    /// The closed fill outline that follows a polygon's rough `edges` (its first pass, in order;
    /// `directions` are the unit directions of the sides they roughen): each edge's own curve,
    /// *cut where it meets its neighbours*, the pieces joined in order (the renderer closes the
    /// last back to the first). The overshoot tails past a corner are left out, so no sliver of
    /// fill pokes out between two crossing strokes, and what remains lies exactly under the
    /// strokes the first pass paints.
    ///
    /// Two consecutive edges meet where the ending one, measured along its own side, is level
    /// with the starting one and vice versa — for edges that cross (the usual overshooting
    /// corner) that is their crossing point, and the joining `.line` has no length. Where the
    /// jitter leaves an end short of its neighbour the strokes do not touch: the short end is
    /// kept whole, the neighbour is cut level with it, and the `.line` bridges the gap.
    ///
    /// No random draws are consumed, and the cut varies continuously with the geometry, so the
    /// outline deforms smoothly under a resize like the strokes it follows.
    static func fillOutline(following edges: [Edge], along directions: [CGPoint]) -> Subpath {
        let count = edges.count
        var starts = [CGFloat](repeating: 0, count: count)
        var ends = [CGFloat](repeating: 1, count: count)
        for index in 0..<count {
            let next = (index + 1) % count
            // Each edge is cut in its own half, so a start cut never passes an end cut.
            var end: CGFloat = 1, start: CGFloat = 0
            for _ in 0..<meetingRounds {
                end = edges[index].parameter(levelWith: edges[next].point(at: start),
                                             along: directions[index], in: 0.5...1)
                start = edges[next].parameter(levelWith: edges[index].point(at: end),
                                              along: directions[next], in: 0...0.5)
            }
            ends[index] = end
            starts[next] = start
        }
        var outline: Subpath = []
        for index in 0..<count {
            let piece = edges[index].piece(from: starts[index], to: ends[index])
            outline.append(outline.isEmpty ? .move(to: piece.start) : .line(to: piece.start))
            outline.append(.cubic(control1: piece.control1, control2: piece.control2, to: piece.end))
        }
        return outline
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

    /// The rough **Freehand** stroke. Smoothing first, roughness after: the stored points are
    /// smoothed (`Freehand.smoothed`), then on every pass each smoothed point is pushed sideways —
    /// along the path's normal — by a smooth bowing profile, and the pass is the Catmull-Rom curve
    /// through the pushed points. One stroke subpath per pass.
    ///
    /// The profile bows the way a rough **Line** does, once per `freehandSpansPerBow` stored spans
    /// (at least once): its knots sit mid-bow at even fractions of the path's arc length, each a
    /// random side and a random `freehandBowFloor` to 1 × `bow` × the effective amplitude, and the
    /// profile eases between them (cosine) to zero at both ends, so a pass starts and ends exactly
    /// on the stored end points. The effective amplitude is the spec's `min(amp, length · 0.12) · k`
    /// with the *bow's* arc length — each bow is roughened like a Line that long — so the wobble is
    /// a few pixels whatever the sampling density, and a tiny stroke's wobble shrinks with it. The
    /// interior points are never anchored, so the two passes part like two coats of paint.
    ///
    /// Each pass consumes two draws per bow, and the bow count depends only on how many points the
    /// stroke has. Arc-length fractions and normals vary continuously with the geometry and do not
    /// change under a translation, so moving a stroke yields the identical path, offset, and
    /// resizing deforms it smoothly — never re-rolls it.
    static func roughFreehand(_ points: [CGPoint], amplitude: CGFloat,
                              random: inout Random) -> [Subpath] {
        let path = Freehand.smoothed(points)
        guard path.count > 1 else { return [] }

        // Arc-length fraction and unit normal of every smoothed point.
        var arc: [CGFloat] = [0]
        arc.reserveCapacity(path.count)
        for index in 1..<path.count {
            arc.append(arc[index - 1] + direction(from: path[index - 1], to: path[index]).length)
        }
        let length = arc[arc.count - 1]
        let fractions = arc.map { length > 0 ? $0 / length : 0 }
        let normals = path.indices.map { index -> CGPoint in
            let tangent = direction(from: path[max(index - 1, 0)],
                                    to: path[min(index + 1, path.count - 1)]).unit
            return CGPoint(x: -tangent.y, y: tangent.x)
        }

        let bows = max(1, (points.count - 1 + freehandSpansPerBow - 1) / freehandSpansPerBow)
        // The knots: anchored at both ends, one mid-bow per bow.
        var positions: [CGFloat] = [0]
        for knot in 0..<bows { positions.append((CGFloat(knot) + 0.5) / CGFloat(bows)) }
        positions.append(1)

        return passFactors.map { factor in
            let effective = effectiveAmplitude(amplitude, edgeLength: length / CGFloat(bows),
                                               passFactor: factor)
            var values: [CGFloat] = [0]
            for _ in 0..<bows {
                let side: CGFloat = random.nextUnit() < 0.5 ? -1 : 1
                let size = freehandBowFloor + (1 - freehandBowFloor) * random.nextUnit()
                values.append(side * size * bow * effective)
            }
            values.append(0)

            var knot = 0
            let pushed = path.indices.map { index -> CGPoint in
                let fraction = fractions[index]
                while knot < positions.count - 2, fraction > positions[knot + 1] { knot += 1 }
                let span = positions[knot + 1] - positions[knot]
                let t = span > 0 ? min(max((fraction - positions[knot]) / span, 0), 1) : 0
                let ease = (1 - cos(.pi * t)) / 2
                let push = values[knot] + (values[knot + 1] - values[knot]) * ease
                return CGPoint(x: path[index].x + normals[index].x * push,
                               y: path[index].y + normals[index].y * push)
            }
            return catmullRom(through: pushed, closed: false)
        }
    }

    // MARK: - Building blocks (shared by every shape)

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
    /// A Line (and an Arrow's shaft) is the two-point case. Draws are consumed pass by pass,
    /// `drawsPerEdge` per edge. An empty or one-point sequence has no edges and returns no strokes.
    /// A **Freehand** stroke does not use it — its edges would be a few pixels long, and the
    /// length cap would flatten them — see `roughFreehand`.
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

        /// The point of the curve at parameter `t` in `0...1`.
        func point(at t: CGFloat) -> CGPoint { blossom(t, t, t) }

        /// The part of the curve between the parameters `from` and `to`, as an edge of its own —
        /// exactly the same curve, cut. `piece(from: 0, to: 1)` is the edge itself.
        func piece(from: CGFloat, to: CGFloat) -> Edge {
            Edge(start: blossom(from, from, from), control1: blossom(from, from, to),
                 control2: blossom(from, to, to), end: blossom(to, to, to))
        }

        /// The parameter within `range` at which the curve is level with `target` measured along
        /// the unit `direction` of the side it roughens (the curve only ever advances along its
        /// side). Clamped to the range's ends when the curve is never level with it there — and a
        /// zero-length edge, which has no direction, returns the range's start.
        func parameter(levelWith target: CGPoint, along direction: CGPoint,
                       in range: ClosedRange<CGFloat>) -> CGFloat {
            func ahead(_ t: CGFloat) -> CGFloat {
                let p = point(at: t)
                return (p.x - target.x) * direction.x + (p.y - target.y) * direction.y
            }
            var low = range.lowerBound, high = range.upperBound
            guard ahead(low) < 0 else { return low }
            guard ahead(high) > 0 else { return high }
            for _ in 0..<bisectionSteps {
                let middle = (low + high) / 2
                if ahead(middle) < 0 { low = middle } else { high = middle }
            }
            return (low + high) / 2
        }

        /// De Casteljau's construction with a separate parameter per level (the cubic's blossom):
        /// equal parameters give a point on the curve, mixed ones the control points of a piece.
        private func blossom(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat) -> CGPoint {
            func mix(_ p: CGPoint, _ q: CGPoint, _ t: CGFloat) -> CGPoint {
                CGPoint(x: p.x * (1 - t) + q.x * t, y: p.y * (1 - t) + q.y * t)
            }
            let p01 = mix(start, control1, a), p12 = mix(control1, control2, a), p23 = mix(control2, end, a)
            return mix(mix(p01, p12, b), mix(p12, p23, b), c)
        }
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
        let length = direction(from: relative(a, to: origin), to: relative(b, to: origin)).length
        return edge(from: a, to: b, origin: origin,
                    effectiveAmplitude: effectiveAmplitude(amplitude, edgeLength: length,
                                                           passFactor: passFactor),
                    anchorStart: anchorStart, anchorEnd: anchorEnd, random: &random)
    }

    /// The spec's `edge(a, b, amp, anchorA, anchorB, k)` with its `eff` already worked out by the
    /// caller — the Rectangle takes it from a side's true length and then hands in the *extended*
    /// (overshooting) ends. The names below map to the pseudocode in issue #76: `draws` is `r`,
    /// `signed` is `s`, `effectiveAmplitude` is `eff`, `along`/`across` are `u`/`n`.
    static func edge(from a: CGPoint, to b: CGPoint, origin: CGPoint, effectiveAmplitude: CGFloat,
                     anchorStart: Bool, anchorEnd: Bool, random: inout Random) -> Edge {
        // Always `drawsPerEdge` (12) draws, as in the spec. The formula reads draws 0–4 and 8–11;
        // draws 5–7 are consumed but deliberately unused, so the draw count per edge stays the
        // spec's fixed 12 and the look of every existing identity is not re-rolled.
        var draws: [CGFloat] = []
        draws.reserveCapacity(drawsPerEdge)
        for _ in 0..<drawsPerEdge { draws.append(random.nextUnit()) }
        func signed(_ index: Int) -> CGFloat { draws[index] * 2 - 1 }

        // Work in the shape's local frame so the result is translation-invariant.
        let localStart = relative(a, to: origin), localEnd = relative(b, to: origin)
        let (along, length) = direction(from: localStart, to: localEnd)
        let across = CGPoint(x: -along.y, y: along.x)

        let t1 = firstControlBase + draws[0] * controlSpread
        let t2 = secondControlBase + draws[1] * controlSpread
        let bend = bow * effectiveAmplitude * signed(2)
        let offset1 = bend + signed(3) * effectiveAmplitude
        let offset2 = bend + signed(4) * effectiveAmplitude

        let control1 = offset(CGPoint(x: localStart.x + along.x * length * t1 + across.x * offset1,
                                      y: localStart.y + along.y * length * t1 + across.y * offset1),
                              by: origin)
        let control2 = offset(CGPoint(x: localStart.x + along.x * length * t2 + across.x * offset2,
                                      y: localStart.y + along.y * length * t2 + across.y * offset2),
                              by: origin)
        let start = anchorStart ? a : offset(CGPoint(x: localStart.x + signed(8) * effectiveAmplitude,
                                                     y: localStart.y + signed(9) * effectiveAmplitude),
                                             by: origin)
        let end = anchorEnd ? b : offset(CGPoint(x: localEnd.x + signed(10) * effectiveAmplitude,
                                                 y: localEnd.y + signed(11) * effectiveAmplitude),
                                         by: origin)
        return Edge(start: start, control1: control1, control2: control2, end: end)
    }

    /// The unit vector from `a` towards `b` and the distance between them; `.zero` when they
    /// coincide, so a zero-length edge has no direction and nothing divides by zero.
    static func direction(from a: CGPoint, to b: CGPoint) -> (unit: CGPoint, length: CGFloat) {
        let dx = b.x - a.x, dy = b.y - a.y
        let length = (dx * dx + dy * dy).squareRoot()
        return (length > 0 ? CGPoint(x: dx / length, y: dy / length) : .zero, length)
    }

    /// `point` in the local frame whose origin is `origin`.
    private static func relative(_ point: CGPoint, to origin: CGPoint) -> CGPoint {
        CGPoint(x: point.x - origin.x, y: point.y - origin.y)
    }

    /// A local-frame `point` put back in place: offset by its frame's `origin`.
    private static func offset(_ point: CGPoint, by origin: CGPoint) -> CGPoint {
        CGPoint(x: point.x + origin.x, y: point.y + origin.y)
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
