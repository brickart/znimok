import AppKit
import SwiftUI

/// Where a Text label's glyphs land on screen, for the two UI renderings of a label — the committed
/// `Text` on the canvas and the inline field while typing. Both are pinned to
/// `AnnotationFont.firstBaseline`, the point the export draws at, so committing never moves a glyph.
///
/// Neither SwiftUI nor AppKit puts the first baseline exactly one CoreText ascent below the top-left:
/// both round the line's baseline to whole points (Playpen's 1.17em ascent makes that visible), and
/// AppKit's field editor indents the text by its line-fragment padding. So each rendering asks its
/// own engine where *it* puts the baseline and shifts by the difference.
enum AnnotationTextPlacement {
    /// The horizontal indent AppKit's field editor gives a line (`NSTextContainer.lineFragmentPadding`
    /// of the window's field editor). Pinned against a live field editor by `AnnotationTextPlacementTests`.
    static let fieldEditorPadding: CGFloat = 2

    /// Where an `AnnotationTextField` showing `font` puts its first baseline, relative to its own
    /// top-left (y down): the field editor's padding across, AppKit's rounded baseline offset down.
    static func fieldFirstBaseline(for font: NSFont) -> CGPoint {
        CGPoint(x: fieldEditorPadding, y: NSLayoutManager().defaultBaselineOffset(for: font))
    }

    /// The top-left to place an `AnnotationTextField` showing `font` at so its first baseline lands
    /// on `baseline` (canvas points).
    static func fieldOrigin(forFirstBaseline baseline: CGPoint, font: NSFont) -> CGPoint {
        let inField = fieldFirstBaseline(for: font)
        return CGPoint(x: baseline.x - inField.x, y: baseline.y - inField.y)
    }
}

extension GraphicsContext {
    /// Draw a committed Text label with its first baseline starting exactly at `baseline` (canvas
    /// points), at `pointSize` in the face `rendering` selects (Playpen Sans, or Clean Style's
    /// system face).
    mutating func drawAnnotationText(_ string: String, color: Color, pointSize: CGFloat,
                                     firstBaseline baseline: CGPoint, rendering: RoughStroke.Rendering) {
        let resolved = resolve(Text(string)
            .font(Font(AnnotationFont.text(size: pointSize, rendering: rendering)))
            .foregroundColor(color))
        let size = resolved.measure(in: CGSize(width: CGFloat.infinity, height: .infinity))
        let ascent = resolved.firstBaseline(in: size)
        draw(resolved, at: CGPoint(x: baseline.x, y: baseline.y - ascent), anchor: .topLeading)
    }
}

/// The on-canvas field a Text label is typed into: borderless, transparent, single-line, in the
/// label's face (Playpen Sans, or the system face under Clean Style). An empty borderless field is
/// invisible until its caret blinks, so the caret *is* the placement feedback. Claiming first
/// responder the instant the field joins the window — rather than hopping through
/// `DispatchQueue.main.async`, whose block can stall until the placing click is released while the
/// run loop is in event-tracking mode — makes the field appear on the same gesture that placed it.
final class AnnotationTextField: NSTextField {
    convenience init(text: String) {
        self.init(string: text)
        isBordered = false
        drawsBackground = false
        focusRingType = .none
        usesSingleLineMode = true
        cell?.wraps = false
        cell?.isScrollable = true
        lineBreakMode = .byClipping
        translatesAutoresizingMaskIntoConstraints = false
    }

    /// Same face, weight and size as the committed label, so committing never reflows.
    func apply(pointSize: CGFloat, color: NSColor, rendering: RoughStroke.Rendering) {
        font = AnnotationFont.text(size: max(pointSize, 1), rendering: rendering) as NSFont
        textColor = color
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        window?.makeFirstResponder(self)
    }

    /// The field editor is laid out once, when editing begins — and focus is claimed on joining the
    /// window, before SwiftUI has sized the field. AppKit doesn't re-lay the field editor out when the
    /// field is later resized (first layout, or a Size pick or Clean Style toggle mid-edit), leaving
    /// the glyphs up to ¾pt off `AnnotationTextPlacement`'s baseline. So on a size change mid-edit,
    /// restart editing in place, keeping the caret/selection.
    override func setFrameSize(_ newSize: NSSize) {
        let resized = newSize != frame.size
        super.setFrameSize(newSize)
        guard resized, let window, let editor = currentEditor() else { return }
        let selection = editor.selectedRange
        window.endEditing(for: self)
        window.makeFirstResponder(self)
        currentEditor()?.selectedRange = selection
    }
}
