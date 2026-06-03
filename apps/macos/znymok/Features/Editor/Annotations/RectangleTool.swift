import Combine
import CoreGraphics
import Foundation

final class RectangleTool: ObservableObject {

    /// Non-nil while a drag is active; the current live rectangle bounds for preview.
    @Published private(set) var draftBounds: CGRect?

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

    /// Returns nil when the resulting rect is degenerate (zero width or zero height).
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

    /// When shiftConstrained, expands the shorter axis to match the longer, producing a square.
    static func computeBounds(from origin: CGPoint, to point: CGPoint, shiftConstrained: Bool) -> CGRect {
        var dx = point.x - origin.x
        var dy = point.y - origin.y
        if shiftConstrained {
            let side = max(abs(dx), abs(dy))
            dx = dx < 0 ? -side : side
            dy = dy < 0 ? -side : side
        }
        return CGRect(
            x: min(origin.x, origin.x + dx),
            y: min(origin.y, origin.y + dy),
            width: abs(dx),
            height: abs(dy)
        )
    }
}
