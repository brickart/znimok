import CoreGraphics
import Foundation

/// Pure image-space geometry shared by the annotation engine and both renderers (ADR 0004, ADR 0007):
/// the **Shift Constraints** (CONTEXT.md), the arrowhead wings, and the point-to-segment distance that
/// makes a one-dimensional arrow grabbable. View-free, so the same math drives hit-testing, the live
/// canvas, and the flattened export identically.
enum AnnotationGeometry {

    // MARK: - Shift Constraints

    /// Snap `point` to the nearest horizontal / vertical / 45-degree direction around `anchor` (the
    /// eight compass directions), keeping the original reach. Used while drawing an arrow (anchor =
    /// the start) and while adjusting an endpoint (anchor = the fixed opposite endpoint).
    static func angleSnapped(_ point: CGPoint, around anchor: CGPoint) -> CGPoint {
        let dx = point.x - anchor.x
        let dy = point.y - anchor.y
        let reach = (dx * dx + dy * dy).squareRoot()
        guard reach > 0 else { return point }

        let step = CGFloat.pi / 4
        let snapped = (atan2(dy, dx) / step).rounded() * step
        return CGPoint(x: anchor.x + cos(snapped) * reach,
                       y: anchor.y + sin(snapped) * reach)
    }

    /// The far corner that turns the `origin`→`point` drag into a square, using the larger dragged
    /// dimension and preserving the drag's direction so the box grows toward the cursor.
    static func squareCorner(from origin: CGPoint, to point: CGPoint) -> CGPoint {
        let dx = point.x - origin.x
        let dy = point.y - origin.y
        let side = max(abs(dx), abs(dy))
        return CGPoint(x: origin.x + (dx < 0 ? -side : side),
                       y: origin.y + (dy < 0 ? -side : side))
    }

    // MARK: - Arrowhead

    /// The arrowhead's length (back-edge offset behind the tip) and width (span across), derived from
    /// the stroke width. One source of truth so the live canvas and the flattened export draw the same
    /// head at the same proportions.
    static func arrowheadMetrics(strokeWidth: CGFloat) -> (length: CGFloat, width: CGFloat) {
        (length: strokeWidth * 3.5, width: strokeWidth * 4)
    }

    /// The two wing points of the arrowhead at `end`, for a head whose back edge is `length` behind the
    /// tip and `width` across. Both renderers stroke `end`→wing to draw an open "V" head.
    static func arrowheadWings(from start: CGPoint, to end: CGPoint,
                               length: CGFloat, width: CGFloat) -> (CGPoint, CGPoint) {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let reach = (dx * dx + dy * dy).squareRoot()
        guard reach > 0 else { return (end, end) }

        // Unit vector pointing back from the tip toward the start, and its perpendicular.
        let back = CGPoint(x: -dx / reach, y: -dy / reach)
        let perp = CGPoint(x: -back.y, y: back.x)
        let base = CGPoint(x: end.x + back.x * length, y: end.y + back.y * length)
        let half = width / 2
        return (CGPoint(x: base.x + perp.x * half, y: base.y + perp.y * half),
                CGPoint(x: base.x - perp.x * half, y: base.y - perp.y * half))
    }

    // MARK: - Hit-testing

    /// The straight-line distance between two points.
    static func distance(from a: CGPoint, to b: CGPoint) -> CGFloat {
        (a - b).magnitude
    }

    /// The shortest distance from `point` to the line segment `a`→`b`, clamped to the segment ends.
    static func distance(from point: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else {
            return (point - a).magnitude
        }
        let t = max(0, min(1, ((point.x - a.x) * dx + (point.y - a.y) * dy) / lengthSquared))
        let projection = CGPoint(x: a.x + t * dx, y: a.y + t * dy)
        return (point - projection).magnitude
    }
}

private extension CGPoint {
    static func - (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        CGPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y)
    }
    var magnitude: CGFloat { (x * x + y * y).squareRoot() }
}
