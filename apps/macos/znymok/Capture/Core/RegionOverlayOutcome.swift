import CoreGraphics

/// What a Capture Overlay gesture resolves to — the pure decision the `RegionOverlayView` /
/// `RegionOverlayWindowController` shells hand their raw mouse/key/focus events to, kept out of AppKit
/// so the drag → commit and every silent-cancel path is unit-tested without launching a window
/// (ADR 0004).
enum RegionOverlayOutcome: Equatable {
    /// A valid drag — commit this normalized, display-clamped selection to the region-capture path.
    case commit(RegionSelection)
    /// Nothing to capture — dismiss the overlay silently, leaving any open Capture Preview untouched.
    /// Reached by a sub-threshold or zero-size drag, Escape, or the overlay losing key focus.
    case cancel
}

/// An input event the Capture Overlay's AppKit shell feeds to the pure decision seam. Modeling every
/// back-out path — sub-threshold/zero-size drag, Escape, resign-key — as one event type keeps "cancel
/// the overlay" a single coherent behavior rather than three scattered shell branches (CONTEXT.md
/// "Capture Overlay").
enum RegionOverlayEvent: Equatable {
    /// A completed drag (mouse-up): `from`/`to` in display-local points (top-left origin), in any of
    /// the four drag directions, with the active display's point `bounds` and backing `scale` for the
    /// clamp + minimum-size gate.
    case dragCompleted(from: CGPoint, to: CGPoint, displayBounds: CGRect, scale: CGFloat)
    /// Escape pressed while the overlay is up.
    case escape
    /// The overlay lost key focus, so it must not stay stuck covering the screen.
    case resignedKey
}

/// The Capture Overlay's pure decision seam (CONTEXT.md "Capture Overlay"). A mouse-up drag becomes an
/// origin-positive, display-clamped `RegionSelection` and commits — unless it falls under the
/// 6-output-pixel floor, which cancels silently so a twitch or a bare click never reaches
/// ScreenCaptureKit. Escape and resign-key are the non-drag back-out paths and also cancel silently.
/// The `NSWindow`/`NSView` plumbing that feeds events here stays a thin, hand-run-verified shell.
enum RegionOverlay {
    static func outcome(for event: RegionOverlayEvent) -> RegionOverlayOutcome {
        switch event {
        case let .dragCompleted(from, to, displayBounds, scale):
            let selection = RegionSelection(from: from, to: to).clamped(to: displayBounds)
            return selection.isBelowMinimum(scale: scale) ? .cancel : .commit(selection)
        case .escape, .resignedKey:
            return .cancel
        }
    }
}
