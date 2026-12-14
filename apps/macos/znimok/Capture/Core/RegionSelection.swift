import CoreGraphics

/// All region-selection geometry as a pure value type (ADR 0004), so the drag math the Capture
/// Overlay relies on — normalization, clamping, the minimum-size gate, and output-pixel conversion —
/// is unit-tested without launching a window or invoking ScreenCaptureKit. The rect lives in
/// **display-local points with a top-left origin**, matching `SCStreamConfiguration.sourceRect`; the
/// overlay (Slice 2) converts its `NSView` coordinates into this space before constructing one.
///
/// Per the **Region Capture** glossary term, a selection under 6 × 6 output pixels cancels silently —
/// `isBelowMinimum(scale:)` is that floor, enforced in output pixels so it behaves identically at
/// @1x and @2x.
struct RegionSelection: Equatable {
    /// The selection rectangle in display-local points (top-left origin), origin-positive regardless
    /// of which direction the drag ran.
    let rect: CGRect

    /// The minimum selection in output pixels. Below this on either axis the caller cancels silently
    /// (3 × 3 pt on a @2x display).
    static let minimumOutputPixels: CGFloat = 6

    /// Normalize a drag between two points — in any of the four directions — into an origin-positive
    /// rect.
    init(from: CGPoint, to: CGPoint) {
        rect = CGRect(x: min(from.x, to.x),
                      y: min(from.y, to.y),
                      width: abs(to.x - from.x),
                      height: abs(to.y - from.y))
    }

    private init(rect: CGRect) {
        self.rect = rect
    }

    /// Clamp the selection to the active display's point bounds, so a drag spilling past a screen
    /// edge captures only the on-screen portion.
    func clamped(to bounds: CGRect) -> RegionSelection {
        RegionSelection(rect: rect.intersection(bounds))
    }

    /// Whether the selection is under the 6-output-pixel floor on either axis. Compared on the raw
    /// points × scale value (not the rounded pixel dims) so the 3 pt @2x boundary stays exact: 3 pt
    /// passes, 2.9 pt cancels.
    func isBelowMinimum(scale: CGFloat) -> Bool {
        rect.width * scale < Self.minimumOutputPixels ||
        rect.height * scale < Self.minimumOutputPixels
    }

    /// The selection's size in real output pixels — the `SCStreamConfiguration.width`/`height` for a
    /// full-Retina crop of the region.
    func outputPixelSize(scale: CGFloat) -> (width: Int, height: Int) {
        (Int((rect.width * scale).rounded()), Int((rect.height * scale).rounded()))
    }

    /// The live `W × H px` badge shown while dragging, e.g. `1280 × 720 px` — output pixels, mirroring
    /// the `CapturedImageMetrics.label` style (Slice 2 renders it on the overlay).
    func sizeBadge(scale: CGFloat) -> String {
        let size = outputPixelSize(scale: scale)
        return "\(size.width) × \(size.height) px"
    }

    /// The live coordinate readout shown at the pointer, e.g. `123, 457` — display-local points
    /// rounded to whole pixels (Slice 2 renders it on the overlay).
    static func coordinateLabel(for point: CGPoint) -> String {
        "\(Int(point.x.rounded())), \(Int(point.y.rounded()))"
    }
}
