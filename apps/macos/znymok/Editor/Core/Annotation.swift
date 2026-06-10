import CoreGraphics
import Foundation

/// A single Editable Annotation (CONTEXT.md) — an object the user can select, move, resize, and
/// delete. All geometry is stored in the captured image's **native pixel coordinates** (ADR 0007),
/// so the model stays a pure, view-free `Core` value type and the flattened export is always
/// pixel-perfect regardless of the live window size.
///
/// Layer 3 Slice 2 ships only the Rectangle shape; Arrow and Text join the same `shape` enum in
/// later slices without touching the collection, hit-testing, history, or reducer around it.
struct Annotation: Identifiable, Equatable {
    let id: ID
    var shape: Shape
    var style: Style

    /// A stable identity so a moved/resized annotation keeps the same handle through Edit History.
    struct ID: Hashable {
        let raw: UUID
        init(_ raw: UUID = UUID()) { self.raw = raw }
    }

    /// The drawable geometry. One case today (Rectangle); Arrow/Text extend it in Slices 3–4.
    enum Shape: Equatable {
        /// An axis-aligned rectangle in image-pixel space, always stored standardized (positive size).
        case rectangle(CGRect)
    }

    /// The visual treatment. Layer 3 renders every annotation in the fixed **Default Annotation
    /// Style** (CONTEXT.md); the per-tool styling controls arrive in Layer 4.
    struct Style: Equatable {
        var strokeColor: RGBAColor
        /// Stroke width in image pixels — a readable "medium" stroke at the capture's full resolution.
        var strokeWidth: CGFloat

        static let `default` = Style(strokeColor: .defaultAnnotation, strokeWidth: 4)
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

extension Annotation.Shape {
    /// The annotation's bounding rectangle in image-pixel space — the area used for body hit-testing
    /// and selection-handle layout.
    var boundingRect: CGRect {
        switch self {
        case .rectangle(let rect):
            return rect
        }
    }

    /// Whether an image-space point falls inside the shape's body (used to pick it for Move).
    func contains(_ point: CGPoint) -> Bool {
        switch self {
        case .rectangle(let rect):
            return rect.contains(point)
        }
    }
}
