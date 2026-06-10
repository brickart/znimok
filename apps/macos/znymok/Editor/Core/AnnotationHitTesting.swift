import CoreGraphics

/// A resize grip on a selected Rectangle's bounding box — four corners and four edge midpoints. The
/// canvas draws these as handles; dragging one resizes the rectangle by moving the corresponding
/// edge(s) while the opposite side stays anchored.
enum ResizeHandle: CaseIterable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

    /// Corners first so that where a corner and an edge handle both fall within grab range, the
    /// corner wins (it offers two-axis resize and is the more useful target).
    static let hitTestOrder: [ResizeHandle] =
        [.topLeft, .topRight, .bottomRight, .bottomLeft, .top, .right, .bottom, .left]

    /// The handle's anchor point on a rectangle in image-pixel space. Image space is y-down
    /// (top-left origin), so `minY` is the visual top edge.
    func position(in rect: CGRect) -> CGPoint {
        switch self {
        case .topLeft:     return CGPoint(x: rect.minX, y: rect.minY)
        case .top:         return CGPoint(x: rect.midX, y: rect.minY)
        case .topRight:    return CGPoint(x: rect.maxX, y: rect.minY)
        case .right:       return CGPoint(x: rect.maxX, y: rect.midY)
        case .bottomRight: return CGPoint(x: rect.maxX, y: rect.maxY)
        case .bottom:      return CGPoint(x: rect.midX, y: rect.maxY)
        case .bottomLeft:  return CGPoint(x: rect.minX, y: rect.maxY)
        case .left:        return CGPoint(x: rect.minX, y: rect.midY)
        }
    }

    /// The rectangle that results from dragging this handle to `point`. Corner handles redraw from
    /// the fixed opposite corner; edge handles move only their own edge. The result is standardized
    /// so width/height stay positive even when the drag crosses past the anchored side.
    func resizing(_ rect: CGRect, to point: CGPoint) -> CGRect {
        var minX = rect.minX, maxX = rect.maxX
        var minY = rect.minY, maxY = rect.maxY

        switch self {
        case .topLeft:     minX = point.x; minY = point.y
        case .top:         minY = point.y
        case .topRight:    maxX = point.x; minY = point.y
        case .right:       maxX = point.x
        case .bottomRight: maxX = point.x; maxY = point.y
        case .bottom:      maxY = point.y
        case .bottomLeft:  minX = point.x; maxY = point.y
        case .left:        minX = point.x
        }

        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY).standardized
    }
}

/// Pure image-space hit-testing for the editor canvas (ADR 0007). Pointer events arrive already
/// mapped into image pixels by the `CanvasTransform`, so these functions never touch a view.
enum AnnotationHitTesting {

    /// The topmost annotation under `point`, honoring **Stacking Order** (CONTEXT.md): the collection
    /// is back-to-front, so the last match found scanning from the front wins. Returns `nil` when the
    /// point hits empty canvas.
    static func topmost(in annotations: [Annotation], at point: CGPoint) -> Annotation.ID? {
        annotations.last { $0.shape.contains(point) }?.id
    }

    /// The resize handle of `annotation` under `point`, or `nil` if none is within `radius` (a
    /// grab tolerance in image pixels the canvas derives from the on-screen handle size). Corners are
    /// preferred over edges when both are in range, so corner resizing always wins at a shared point.
    static func handle(of annotation: Annotation,
                       at point: CGPoint,
                       radius: CGFloat) -> ResizeHandle? {
        let rect = annotation.shape.boundingRect
        return ResizeHandle.hitTestOrder.first { handle in
            let p = handle.position(in: rect)
            return abs(p.x - point.x) <= radius && abs(p.y - point.y) <= radius
        }
    }
}
