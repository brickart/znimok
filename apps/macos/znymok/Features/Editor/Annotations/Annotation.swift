import CoreGraphics
import Foundation

/// A single editable annotation object — can be selected, moved, deleted, and minimally adjusted.
struct Annotation: Identifiable, Equatable {
    let id: UUID
    var geometry: AnnotationGeometry
    var style: AnnotationStyle

    init(id: UUID = UUID(), geometry: AnnotationGeometry, style: AnnotationStyle = .default) {
        self.id = id
        self.geometry = geometry
        self.style = style
    }
}

/// The shape and placement of an annotation on the canvas.
enum AnnotationGeometry: Equatable {
    case arrow(start: CGPoint, end: CGPoint)
    case rect(bounds: CGRect)
    case text(bounds: CGRect, content: String)
    case blur(bounds: CGRect)

    func moved(by delta: CGVector) -> AnnotationGeometry {
        switch self {
        case .arrow(let start, let end):
            return .arrow(
                start: CGPoint(x: start.x + delta.dx, y: start.y + delta.dy),
                end: CGPoint(x: end.x + delta.dx, y: end.y + delta.dy)
            )
        case .rect(let bounds):
            return .rect(bounds: bounds.offsetBy(dx: delta.dx, dy: delta.dy))
        case .text(let bounds, let content):
            return .text(bounds: bounds.offsetBy(dx: delta.dx, dy: delta.dy), content: content)
        case .blur(let bounds):
            return .blur(bounds: bounds.offsetBy(dx: delta.dx, dy: delta.dy))
        }
    }

    /// Whether this geometry type exposes resize handles (rect, text, blur — not arrow).
    var supportsResizing: Bool {
        switch self {
        case .rect, .text, .blur: return true
        case .arrow: return false
        }
    }

    /// The bounding rect for rect/text/blur geometries; nil for arrow.
    var rectBounds: CGRect? {
        switch self {
        case .rect(let bounds): return bounds
        case .text(let bounds, _): return bounds
        case .blur(let bounds): return bounds
        case .arrow: return nil
        }
    }

    /// Returns a copy of this geometry with updated bounds. Arrow geometry is returned unchanged.
    func withBounds(_ newBounds: CGRect) -> AnnotationGeometry {
        switch self {
        case .rect: return .rect(bounds: newBounds)
        case .text(_, let content): return .text(bounds: newBounds, content: content)
        case .blur: return .blur(bounds: newBounds)
        case .arrow: return self
        }
    }
}

/// The eight cardinal resize handles for rect-like annotations.
enum ResizingHandle: Equatable, CaseIterable {
    case topLeft, topCenter, topRight
    case middleLeft, middleRight
    case bottomLeft, bottomCenter, bottomRight
}
