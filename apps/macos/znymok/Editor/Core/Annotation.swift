import CoreGraphics
import Foundation

/// A single Editable Annotation (CONTEXT.md) — an object the user can select, move, resize, and
/// delete. All geometry is stored in the captured image's **native pixel coordinates** (ADR 0007),
/// so the model stays a pure, view-free `Core` value type and the flattened export is always
/// pixel-perfect regardless of the live window size.
///
/// Layer 3 Slice 2 ships the Rectangle shape; Slice 3 adds the Arrow. Each new shape joins the same
/// `shape` enum without touching the collection, history, or reducer around it.
struct Annotation: Identifiable, Equatable {
    let id: ID
    var shape: Shape
    var style: Style

    /// A stable identity so a moved/resized annotation keeps the same handle through Edit History.
    struct ID: Hashable {
        let raw: UUID
        init(_ raw: UUID = UUID()) { self.raw = raw }
    }

    /// The drawable geometry in image-pixel space.
    enum Shape: Equatable {
        /// An axis-aligned rectangle in image-pixel space, always stored standardized (positive size).
        case rectangle(CGRect)
        /// A straight arrow from `start` to `end`; the head is drawn at `end`. Endpoints are stored
        /// as given (not standardized) so each can be adjusted independently.
        case arrow(start: CGPoint, end: CGPoint)
        /// A straight Line (CONTEXT.md) from `start` to `end` — an Arrow with no head. Endpoints are
        /// stored as given (not standardized) so each can be adjusted independently.
        case line(start: CGPoint, end: CGPoint)
        /// An Ellipse (CONTEXT.md) inscribed in its bounding rectangle, always stored standardized
        /// (positive size). It carries Rectangle's modifier set and is selected/resized by the box.
        case ellipse(CGRect)
        /// A text label: the `string` drawn top-left inside `box`. The box is the label's bounds in
        /// image-pixel space — the shell measures the typed string at the font size and writes the box
        /// back so the Core stays view-free (it never measures text). Text remains editable (re-open by
        /// double-click), and an empty box is never committed.
        case text(CGRect, string: String)
        /// A Manual Redaction region (ADR 0008): an axis-aligned rectangle, stored standardized, whose
        /// pixels render through `RedactionEffect` sampling the original screenshot. It lives in the
        /// **Redaction Band** beneath every other annotation regardless of creation order.
        case redaction(CGRect)
    }

    /// The visual treatment — the full Layer 4 modifier matrix (CONTEXT.md "Contextual Modifiers"),
    /// carried per object so Slice 4 adds header controls only, never model migrations. Each shape
    /// reads the fields that apply to it and ignores the rest.
    struct Style: Equatable {
        var strokeColor: RGBAColor
        /// Stroke width in image pixels — a readable "medium" stroke at the capture's full resolution.
        var strokeWidth: CGFloat
        /// Text size in image pixels — a readable "medium" label at the capture's full resolution.
        /// Unused by the rectangle and arrow shapes.
        var fontSize: CGFloat
        /// Rectangle Fill (CONTEXT.md): `nil` is the None option. Only the rectangle shape reads it.
        var fillColor: RGBAColor? = nil
        /// Manual Redaction effect choice; only the redaction shape reads these. The renderers stay
        /// fixed at strong Pixelate until Slice 4 wires the mode/strength controls and effect math.
        var redactionMode: RedactionEffect.Mode = .pixelate
        var redactionStrength: RedactionEffect.Strength = RedactionEffect.defaultStrength

        static let `default` = Style(strokeColor: .defaultAnnotation, strokeWidth: 4, fontSize: 32)

        /// The effect this style asks of `RedactionEffect` — the key the preview cache and the
        /// export flatten share, so both always crop the same per-variant render.
        var redactionVariant: RedactionEffect.Variant {
            RedactionEffect.Variant(mode: redactionMode, strength: redactionStrength)
        }
    }
}

/// A view-free RGBA color (0...1 components) so the `Core` annotation model carries its own color
/// without importing SwiftUI/AppKit. The shell bridges it to `CGColor`/`Color` at the edges.
struct RGBAColor: Equatable {
    var red: CGFloat
    var green: CGFloat
    var blue: CGFloat
    var alpha: CGFloat

    /// The **Default Annotation Style** orange-red, built from the single `EditorAccent` source of
    /// truth shared with the Editor Header accent.
    static let defaultAnnotation = RGBAColor(red: EditorAccent.red,
                                             green: EditorAccent.green,
                                             blue: EditorAccent.blue,
                                             alpha: 1)

    /// The `CGColor` bridge for rendering into a flatten/canvas context.
    var cgColor: CGColor {
        CGColor(red: red, green: green, blue: blue, alpha: alpha)
    }
}

extension Annotation {
    /// Whether this annotation lives in the Redaction Band (ADR 0008).
    var isRedaction: Bool {
        if case .redaction = shape { return true }
        return false
    }

    /// The annotations in back-to-front **render** order: the Redaction Band first (beneath
    /// everything), then the normal Stacking Order band — creation order within each. The canvas,
    /// the export flatten, and topmost hit-testing all read this one ordering, so what you click is
    /// what you see and what you see is what exports.
    static func renderOrder(_ annotations: [Annotation]) -> [Annotation] {
        annotations.filter(\.isRedaction) + annotations.filter { !$0.isRedaction }
    }
}

extension Annotation.Shape {
    /// The annotation's bounding rectangle in image-pixel space — the area used for body hit-testing
    /// and selection-handle layout.
    var boundingRect: CGRect {
        switch self {
        case .rectangle(let rect), .redaction(let rect), .ellipse(let rect):
            return rect
        case .arrow(let start, let end), .line(let start, let end):
            return CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                          width: abs(end.x - start.x), height: abs(end.y - start.y))
        case .text(let box, _):
            return box
        }
    }

    /// Whether an image-space point falls inside the shape's body (used to pick it for Move).
    /// `tolerance` is a grab band in image pixels: a filled rectangle has area and ignores it, but a
    /// one-dimensional arrow is only grabbable within `tolerance` of its line segment.
    func contains(_ point: CGPoint, tolerance: CGFloat = 0) -> Bool {
        switch self {
        case .rectangle(let rect), .redaction(let rect), .ellipse(let rect):
            // Ellipse is selected by its bounding box exactly like a rectangle — no precise
            // on-curve hit area (CONTEXT.md "Ellipse").
            return rect.contains(point)
        case .arrow(let start, let end), .line(let start, let end):
            return AnnotationGeometry.distance(from: point, toSegment: start, end) <= tolerance
        case .text(let box, _):
            return box.contains(point)
        }
    }

    /// The same shape translated by `delta` — used to move the whole annotation as one undoable drag.
    func offset(by delta: CGVector) -> Annotation.Shape {
        switch self {
        case .rectangle(let rect):
            return .rectangle(rect.offsetBy(dx: delta.dx, dy: delta.dy))
        case .redaction(let rect):
            return .redaction(rect.offsetBy(dx: delta.dx, dy: delta.dy))
        case .ellipse(let rect):
            return .ellipse(rect.offsetBy(dx: delta.dx, dy: delta.dy))
        case .arrow(let start, let end):
            return .arrow(start: CGPoint(x: start.x + delta.dx, y: start.y + delta.dy),
                          end: CGPoint(x: end.x + delta.dx, y: end.y + delta.dy))
        case .line(let start, let end):
            return .line(start: CGPoint(x: start.x + delta.dx, y: start.y + delta.dy),
                         end: CGPoint(x: end.x + delta.dx, y: end.y + delta.dy))
        case .text(let box, let string):
            return .text(box.offsetBy(dx: delta.dx, dy: delta.dy), string: string)
        }
    }
}
