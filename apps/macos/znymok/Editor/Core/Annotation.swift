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
        /// A Number Marker (CONTEXT.md): a filled callout badge placed by a single click at `center`.
        /// It stores **only the point** — the displayed digit is *derived* from creation order
        /// (`Annotation.numberSequence`) and the badge diameter lives in `Style.markerSize`, so a
        /// badge never carries a number or a size of its own.
        case number(center: CGPoint)
        /// A text label: the `string` drawn top-left inside `box`. The box is the label's bounds in
        /// image-pixel space — the shell measures the typed string at the font size and writes the box
        /// back so the Core stays view-free (it never measures text). Text remains editable (re-open by
        /// double-click), and an empty box is never committed.
        case text(CGRect, string: String)
        /// A Manual Redaction region (ADR 0008): an axis-aligned rectangle, stored standardized, whose
        /// pixels render through `RedactionEffect` sampling the original screenshot. It lives in the
        /// **Redaction Band** beneath every other annotation regardless of creation order.
        case redaction(CGRect)
        /// A **Freehand** stroke (CONTEXT.md): the points a drag sampled, in order, in image-pixel
        /// space. Rendering and hit-testing go through the smoothed path (`Freehand.smoothed`), never
        /// the raw samples. It is moved and resized as a whole by its bounding box — no point-level
        /// editing. Always at least two distinct points once committed.
        case freehand(points: [CGPoint])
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
        /// Rectangle Fill (CONTEXT.md): `nil` is the None option. The rectangle/ellipse shapes read it
        /// as their fill; the **Number Marker** badge reuses it as its primary (circle) color — a
        /// number badge always carries a real fill, never None.
        var fillColor: RGBAColor? = nil
        /// The **Number Marker** badge diameter in image pixels — a discrete Small/Medium/Large choice
        /// (resolution-independent, ADR 0007). Only the number shape reads it.
        var markerSize: MarkerSize = .medium
        /// Manual Redaction effect choice; only the redaction shape reads these. The renderers stay
        /// fixed at strong Pixelate until Slice 4 wires the mode/strength controls and effect math.
        var redactionMode: RedactionEffect.Mode = .pixelate
        var redactionStrength: RedactionEffect.Strength = RedactionEffect.defaultStrength

        static let `default` = Style(strokeColor: .defaultAnnotation, strokeWidth: 4, fontSize: 32)

        /// The Number Marker's starting style: an orange-red badge fill, a white (auto-contrast) digit,
        /// medium size (CONTEXT.md "Number Marker"). The Number tool's Session Style Default falls back
        /// to this rather than the shared `.default`, which carries no fill.
        static let numberDefault = Style(strokeColor: .defaultAnnotation, strokeWidth: 4, fontSize: 32,
                                         fillColor: .defaultAnnotation, markerSize: .medium)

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

    /// A digit color that stays legible on this fill (CONTEXT.md "Number Marker": the digit color is
    /// derived for contrast, white / auto). Light fills get a near-black digit; everything else gets
    /// white, so the badge number reads without the user managing a second color.
    var contrastingDigit: RGBAColor {
        // Perceptual luminance (Rec. 601) on the un-premultiplied components.
        let luminance = 0.299 * red + 0.587 * green + 0.114 * blue
        return luminance > 0.6
            ? RGBAColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1)
            : RGBAColor(red: 1, green: 1, blue: 1, alpha: 1)
    }
}

/// The **Number Marker** badge size (CONTEXT.md): a discrete Small/Medium/Large choice — no
/// drag-resize — expressed as a diameter in image pixels so the badge is the same physical size
/// regardless of the capture's display density (ADR 0007).
enum MarkerSize: CaseIterable, Equatable {
    case small, medium, large

    /// The badge diameter in image pixels.
    var diameter: CGFloat {
        switch self {
        case .small:  return 28
        case .medium: return 40
        case .large:  return 56
        }
    }
}

extension Annotation {
    /// Whether this annotation lives in the Redaction Band (ADR 0008).
    var isRedaction: Bool {
        if case .redaction = shape { return true }
        return false
    }

    /// Whether this annotation is a Number Marker badge.
    var isNumber: Bool {
        if case .number = shape { return true }
        return false
    }

    /// The digit each Number Marker badge displays, **derived from creation order** (CONTEXT.md):
    /// the n-th number badge created reads `n`, so the set always reads a clean 1…N with no gaps.
    /// Deleting any badge re-derives the rest for free, and the document snapshot already captures
    /// the order — there is no stored number to migrate. Non-number annotations are absent from the
    /// map. A pure ordering helper, sibling to `renderOrder`.
    static func numberSequence(_ annotations: [Annotation]) -> [Annotation.ID: Int] {
        var sequence: [Annotation.ID: Int] = [:]
        var digit = 0
        for annotation in annotations where annotation.isNumber {
            digit += 1
            sequence[annotation.id] = digit
        }
        return sequence
    }

    /// The badge diameter in image pixels for a Number Marker (zero for any other shape) — the size
    /// lives in `Style`, so the badge's geometry needs the whole annotation, not just its shape.
    var markerDiameter: CGFloat { isNumber ? style.markerSize.diameter : 0 }

    /// The annotation's bounding rect in image space. A Number Marker's box is derived from its center
    /// and `Style.markerSize`; every other shape's box is self-contained on the shape.
    var boundingRect: CGRect {
        if case .number(let center) = shape {
            let radius = markerDiameter / 2
            return CGRect(x: center.x - radius, y: center.y - radius,
                          width: markerDiameter, height: markerDiameter)
        }
        return shape.boundingRect
    }

    /// Whether an image-space point falls on the annotation's body (used to pick it for Select/Move).
    /// A Number Marker is grabbable anywhere inside its badge circle; every other shape defers to the
    /// self-contained `Shape.contains` (with its grab-band tolerance for one-dimensional shapes).
    func contains(_ point: CGPoint, tolerance: CGFloat = 0) -> Bool {
        if case .number(let center) = shape {
            return hypot(point.x - center.x, point.y - center.y) <= markerDiameter / 2 + tolerance
        }
        return shape.contains(point, tolerance: tolerance)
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
        case .freehand(let points):
            return Freehand.boundingRect(of: points)
        case .number(let center):
            // The badge size lives in `Style`; the shape alone only knows its center. Real callers use
            // `Annotation.boundingRect`, which folds in the diameter — this is the degenerate fallback.
            return CGRect(origin: center, size: .zero)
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
        case .freehand(let points):
            // Grabbed along the stroke like an Arrow or a Line, within the same grab band, measured
            // to the smoothed path's segments — not anywhere in its bounding box.
            return Freehand.distance(from: point, toStroke: points) <= tolerance
        case .number:
            // A badge's hit area depends on `Style.markerSize`; pick it through `Annotation.contains`,
            // which knows the diameter. The shape alone can't decide, so it never claims the point.
            return false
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
        case .number(let center):
            return .number(center: CGPoint(x: center.x + delta.dx, y: center.y + delta.dy))
        case .freehand(let points):
            return .freehand(points: points.map { CGPoint(x: $0.x + delta.dx, y: $0.y + delta.dy) })
        }
    }
}
