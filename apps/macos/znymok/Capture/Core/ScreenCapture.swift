import CoreGraphics

/// Pixel dimensions and backing scale of a captured image, plus the small label the throwaway
/// Capture Preview shows for verification (PRD User Story 20). Pure value type so the label
/// formatting — the only logic worth testing here — is unit-tested without launching the app or
/// capturing a real screen (ADR 0004).
struct CapturedImageMetrics: Equatable {
    /// Width of the captured image in real pixels (e.g. 2880 on a 1440-pt Retina display).
    let pixelWidth: Int
    /// Height of the captured image in real pixels.
    let pixelHeight: Int
    /// Backing scale factor of the captured display — 2 for Retina, 1 otherwise.
    let scale: CGFloat

    /// The Capture Preview's verification label, e.g. `2880 × 1800 px · @2x`. Pixel dimensions prove
    /// the capture's resolution; the scale suffix proves Retina handling at a glance.
    var label: String {
        "\(pixelWidth) × \(pixelHeight) px · @\(scaleText)x"
    }

    /// Whole scales read as `2`, fractional scales keep one decimal (`1.5`) — never a trailing `.0`.
    private var scaleText: String {
        scale == scale.rounded() ? String(Int(scale)) : String(format: "%.1f", scale)
    }
}

/// A freshly captured screen image: the raw `CGImage` from ScreenCaptureKit plus its metrics. The
/// Capture Preview renders the image and shows the metrics' label.
struct CapturedImage {
    let cgImage: CGImage
    let metrics: CapturedImageMetrics
}

/// What the app needs from the impure screen-capture layer, expressed without AppKit/ScreenCaptureKit
/// so features depend only on this `Core` protocol (ADR 0004). `CaptureLive` is the real
/// `SCScreenshotManager` implementation (ADR 0002); tests can substitute a stub. Captures the full
/// active display — the one containing the cursor — with the cursor excluded, read from the live
/// screen.
@MainActor
protocol ScreenCapture {
    /// Capture the full active display and return the image plus its metrics. Throws if no display
    /// can be captured. Superseded by `captureRegion(_:excludingWindowIDs:)` once the Capture Overlay
    /// is wired (Layer 2, Slice 2).
    func captureActiveDisplay() async throws -> CapturedImage

    /// Capture a sub-rectangle of the active display — the **region-capture** path (PRD User Stories
    /// 16–20). The selection is in display-local points; it is clamped to the display bounds, cropped
    /// at full Retina resolution, and the given windows are excluded so the Capture Overlay's chrome
    /// never bakes into the shot (Slice 2). The cursor is excluded as for the full-display path.
    func captureRegion(_ selection: RegionSelection,
                       excludingWindowIDs: [CGWindowID]) async throws -> CapturedImage
}
