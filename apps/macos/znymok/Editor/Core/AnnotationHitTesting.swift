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

/// A draggable adjustment grip on the selected annotation: the eight resize grips of a Rectangle (or
/// of any shape resized by its bounding box — Ellipse, Redaction, Freehand), or one of an Arrow's or
/// a Line's two endpoints. The canvas draws these as handles; dragging one reshapes the annotation
/// while the rest of it stays anchored.
enum AnnotationHandle: Equatable {
    case rectangle(ResizeHandle)
    case arrowStart
    case arrowEnd
    case lineStart
    case lineEnd

    /// The shape that results from dragging this handle to `point`. `constrained` applies the **Shift
    /// Constraints** (CONTEXT.md): an arrow endpoint snaps to horizontal / vertical / 45 degrees around
    /// the fixed opposite endpoint. A mismatched handle/shape pair leaves the shape untouched.
    func adjusting(_ shape: Annotation.Shape, to point: CGPoint, constrained: Bool) -> Annotation.Shape {
        switch (self, shape) {
        case let (.rectangle(handle), .rectangle(rect)):
            return .rectangle(handle.resizing(rect, to: point))
        case let (.rectangle(handle), .redaction(rect)):
            return .redaction(handle.resizing(rect, to: point))
        case let (.rectangle(handle), .ellipse(rect)):
            return .ellipse(handle.resizing(rect, to: point))
        case let (.rectangle(handle), .freehand(points)):
            // A Freehand stroke resizes by its bounding box: every point scales with the box.
            let box = Freehand.boundingRect(of: points)
            return .freehand(points: Freehand.scaled(points, from: box, to: handle.resizing(box, to: point)))
        case let (.arrowStart, .arrow(_, end)):
            let start = constrained ? AnnotationGeometry.angleSnapped(point, around: end) : point
            return .arrow(start: start, end: end)
        case let (.arrowEnd, .arrow(start, _)):
            let end = constrained ? AnnotationGeometry.angleSnapped(point, around: start) : point
            return .arrow(start: start, end: end)
        case let (.lineStart, .line(_, end)):
            let start = constrained ? AnnotationGeometry.angleSnapped(point, around: end) : point
            return .line(start: start, end: end)
        case let (.lineEnd, .line(start, _)):
            let end = constrained ? AnnotationGeometry.angleSnapped(point, around: start) : point
            return .line(start: start, end: end)
        default:
            return shape
        }
    }
}

/// Pure image-space hit-testing for the editor canvas (ADR 0007). Pointer events arrive already
/// mapped into image pixels by the `CanvasTransform`, so these functions never touch a view.
enum AnnotationHitTesting {

    /// The topmost annotation under `point` — the **visual** top, honoring Stacking Order and the
    /// Redaction Band (ADR 0008): the render order is back-to-front, so the last match scanning from
    /// the front wins, and an annotation drawn over a redaction is picked even when the redaction was
    /// created later. `tolerance` is the grab band for one-dimensional shapes (an arrow); filled
    /// shapes ignore it. Returns `nil` when the point hits empty canvas.
    static func topmost(in annotations: [Annotation],
                        at point: CGPoint,
                        tolerance: CGFloat = 0) -> Annotation.ID? {
        Annotation.renderOrder(annotations).last { $0.contains(point, tolerance: tolerance) }?.id
    }

    /// The adjustment handle of `annotation` under `point`, or `nil` if none is within `radius` (a
    /// grab tolerance in image pixels the canvas derives from the on-screen handle size). For a
    /// rectangle, corners are preferred over edges; for an arrow, the nearer endpoint wins.
    static func handle(of annotation: Annotation,
                       at point: CGPoint,
                       radius: CGFloat) -> AnnotationHandle? {
        switch annotation.shape {
        case .rectangle, .redaction, .ellipse, .freehand:
            // A Freehand stroke has no point-level editing: just the eight grips of its bounding box.
            let box = annotation.shape.boundingRect
            let handle = ResizeHandle.hitTestOrder.first {
                within($0.position(in: box), of: point, radius: radius)
            }
            return handle.map(AnnotationHandle.rectangle)
        case .arrow(let start, let end):
            return nearerEndpoint(to: point, radius: radius, start: (.arrowStart, start), end: (.arrowEnd, end))
        case .line(let start, let end):
            return nearerEndpoint(to: point, radius: radius, start: (.lineStart, start), end: (.lineEnd, end))
        case .text, .number:
            // Neither a Text label nor a Number Marker badge has resize/endpoint handles — both move
            // by dragging their body (a badge has no drag-to-size at all). Nothing to grab here.
            return nil
        }
    }

    /// The nearer of a two-endpoint shape's grips under `point` within `radius` — the shared pick for
    /// an Arrow's and a Line's endpoint handles. Returns `nil` when neither endpoint is in range.
    private static func nearerEndpoint(to point: CGPoint, radius: CGFloat,
                                       start: (AnnotationHandle, CGPoint),
                                       end: (AnnotationHandle, CGPoint)) -> AnnotationHandle? {
        [end, start]
            .filter { within($0.1, of: point, radius: radius) }
            .min { AnnotationGeometry.distance(from: point, to: $0.1)
                 < AnnotationGeometry.distance(from: point, to: $1.1) }?
            .0
    }

    private static func within(_ a: CGPoint, of b: CGPoint, radius: CGFloat) -> Bool {
        abs(a.x - b.x) <= radius && abs(a.y - b.y) <= radius
    }
}
