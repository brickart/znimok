import Combine
import CoreGraphics
import Foundation

/// Manages live rectangle drawing state during a drag gesture (PRD #43, #59, #66).
///
/// Call beginDrag(at:) on mouse-down, updateDrag(to:shiftConstrained:) on mouse-drag,
/// and endDrag(to:shiftConstrained:canvas:) on mouse-up.
/// On mouse-up a non-degenerate rectangle is added to AnnotationCanvas (Tool Persistence preserved).
final class RectangleTool: ObservableObject {

    /// Non-nil while a drag is active; the current live rectangle bounds for preview.
    @Published private(set) var draftBounds: CGRect? = nil

    private var dragOrigin: CGPoint?

    // MARK: - Drag lifecycle

    func beginDrag(at point: CGPoint) {
        dragOrigin = point
        draftBounds = CGRect(origin: point, size: .zero)
    }

    func updateDrag(to point: CGPoint, shiftConstrained: Bool = false) {
        guard let origin = dragOrigin else { return }
        draftBounds = Self.computeBounds(from: origin, to: point, shiftConstrained: shiftConstrained)
    }

    /// Completes the drag. If the resulting bounds are non-degenerate (width > 0 and height > 0),
    /// creates an Annotation with the canvas's current style and adds it to the canvas.
    /// Returns the created annotation, or nil if the drag was too small.
    @discardableResult
    func endDrag(to point: CGPoint, shiftConstrained: Bool = false, canvas: AnnotationCanvas) -> Annotation? {
        guard let origin = dragOrigin else { return nil }
        dragOrigin = nil
        draftBounds = nil
        let bounds = Self.computeBounds(from: origin, to: point, shiftConstrained: shiftConstrained)
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        let annotation = Annotation(geometry: .rect(bounds: bounds), style: canvas.currentStyle)
        canvas.add(annotation)
        return annotation
    }

    // MARK: - Geometry

    /// Computes a normalized CGRect from two drag points.
    /// When shiftConstrained is true the shorter axis is expanded to match the longer, producing a square.
    static func computeBounds(from origin: CGPoint, to point: CGPoint, shiftConstrained: Bool) -> CGRect {
        var dx = point.x - origin.x
        var dy = point.y - origin.y
        if shiftConstrained {
            let side = max(abs(dx), abs(dy))
            dx = dx < 0 ? -side : side
            dy = dy < 0 ? -side : side
        }
        return CGRect(
            x: dx < 0 ? origin.x + dx : origin.x,
            y: dy < 0 ? origin.y + dy : origin.y,
            width: abs(dx),
            height: abs(dy)
        )
    }
}
