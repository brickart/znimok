import CoreGraphics

/// Pixel dimensions and backing scale of a captured image. The Temporary Editor uses `scale` to draw
/// a Retina capture at its natural point size (`CanvasTransform`) and exports at the full pixel size.
struct CapturedImageMetrics: Equatable {
    /// Width of the captured image in real pixels (e.g. 2880 on a 1440-pt Retina display).
    let pixelWidth: Int
    /// Height of the captured image in real pixels.
    let pixelHeight: Int
    /// Backing scale factor of the captured display — 2 for Retina, 1 otherwise.
    let scale: CGFloat
}

/// A freshly captured screen image: the raw `CGImage` from ScreenCaptureKit plus its metrics. The
/// Temporary Editor renders the image on the canvas and flattens it for export.
struct CapturedImage {
    let cgImage: CGImage
    let metrics: CapturedImageMetrics
}

/// What the app needs from the impure screen-capture layer, expressed without AppKit/ScreenCaptureKit
/// so features depend only on this `Core` protocol (ADR 0004). `CaptureLive` is the real
/// `SCScreenshotManager` implementation (ADR 0002); tests can substitute a stub. Captures a region of
/// the active display — the one containing the cursor — with the cursor excluded, read from the live
/// screen.
@MainActor
protocol ScreenCapture {
    /// Capture a sub-rectangle of the active display — the **region-capture** path (PRD User Stories
    /// 16–20). The selection is in display-local points; it is clamped to the display bounds, cropped
    /// at full Retina resolution, and the given windows are excluded so the Capture Overlay's chrome
    /// never bakes into the shot (Slice 2). The cursor is excluded as for the full-display path.
    func captureRegion(_ selection: RegionSelection,
                       excludingWindowIDs: [CGWindowID]) async throws -> CapturedImage
}
