import CoreGraphics

/// The pure derivation of a region capture's ScreenCaptureKit parameters (ADR 0004): a
/// `RegionSelection` + the display's backing scale + the windows to hide become a `sourceRect` (the
/// portion of the display to grab, in points), the output pixel dimensions, and the set of window
/// IDs to exclude. Extracting this as a value type keeps the geometry unit-testable without invoking
/// ScreenCaptureKit — `CaptureLive` maps the result onto `SCContentFilter` / `SCStreamConfiguration`
/// in a thin, hand-run-verified shell.
///
/// `excludedWindowIDs` is empty in Slice 1 (there is no overlay yet); the Capture Overlay window is
/// added to it in Slice 2 so the overlay's own chrome never bakes into the shot.
struct RegionCaptureConfig: Equatable {
    /// The sub-rectangle of the display to capture, in display-local points (top-left origin).
    let sourceRect: CGRect
    /// Output buffer width in real pixels — the region's point width scaled to native resolution.
    let pixelWidth: Int
    /// Output buffer height in real pixels.
    let pixelHeight: Int
    /// The `CGWindowID`s to exclude from the capture (the live shell maps these to `SCWindow`s).
    let excludedWindowIDs: [CGWindowID]

    /// Derive the capture parameters for a selection on a display of the given backing scale, hiding
    /// the given windows. The selection is taken as-is — `CaptureLive` clamps it to the display
    /// bounds first.
    static func derive(selection: RegionSelection,
                       scale: CGFloat,
                       excludingWindowIDs: [CGWindowID] = []) -> RegionCaptureConfig {
        let size = selection.outputPixelSize(scale: scale)
        return RegionCaptureConfig(sourceRect: selection.rect,
                                   pixelWidth: size.width,
                                   pixelHeight: size.height,
                                   excludedWindowIDs: excludingWindowIDs)
    }
}
