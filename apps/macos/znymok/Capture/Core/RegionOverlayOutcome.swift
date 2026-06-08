import CoreGraphics

/// What a completed Capture Overlay gesture resolves to — the pure decision the `RegionOverlayView`
/// shell hands its raw mouse/key events to, kept out of AppKit so the drag → commit/cancel logic is
/// unit-tested without launching a window (ADR 0004).
enum RegionOverlayOutcome: Equatable {
    /// A valid drag — commit this normalized, display-clamped selection to the region-capture path.
    case commit(RegionSelection)
    /// Nothing to capture (a sub-threshold drag or zero-size click) — dismiss the overlay silently.
    /// Slice 3 adds the Escape / resign-key cancel transitions that also resolve here.
    case cancel
}

/// The Capture Overlay's pure decision seam (CONTEXT.md "Capture Overlay"). Slice 2 models the
/// **commit** transition: a mouse-up drag becomes an origin-positive, display-clamped `RegionSelection`
/// and commits — unless it falls under the 6-output-pixel floor, which cancels silently so a twitch or
/// a bare click never reaches ScreenCaptureKit. Slice 3 extends this seam with the Escape and
/// resign-key cancel transitions; the `NSWindow`/`NSView` plumbing that feeds it stays a thin,
/// hand-run-verified shell.
enum RegionOverlay {
    /// Resolve a completed drag (mouse-up) on a display of the given point `bounds` and backing
    /// `scale`. `from`/`to` are in display-local points (top-left origin), in any of the four drag
    /// directions.
    static func outcomeForDrag(from: CGPoint,
                               to: CGPoint,
                               displayBounds: CGRect,
                               scale: CGFloat) -> RegionOverlayOutcome {
        let selection = RegionSelection(from: from, to: to).clamped(to: displayBounds)
        return selection.isBelowMinimum(scale: scale) ? .cancel : .commit(selection)
    }
}
