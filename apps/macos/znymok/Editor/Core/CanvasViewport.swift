import CoreGraphics

/// Basic Zoom (CONTEXT.md): the interactive viewport state layered over `CanvasTransform`'s
/// pixel↔point mapping (ADR 0007) — the current zoom scale plus the image's pan origin, with all
/// the clamping and anchor-point math as pure, unit-testable value code. The canvas shell feeds it
/// gestures and its size; annotations never notice, because stored geometry stays in image pixels.
///
/// Coordinates: `canvasSize` and `origin` are in canvas points with a top-left origin. `inset` is
/// the checkerboard breathing room preserved around the image at fit and at the pan limits.
/// **100% is pixel-perfect** — `scale == 1 / displayScale`, one image pixel per device pixel.
struct CanvasViewport: Equatable {
    /// The captured image's size in real pixels.
    let imagePixelSize: CGSize
    /// The capture's backing scale; 100% zoom means `scale == 1 / displayScale`.
    let displayScale: CGFloat
    /// Breathing room (canvas points) kept around the image at fit and at the pan limits.
    let inset: CGFloat

    /// The canvas area available to the viewport, in points.
    private(set) var canvasSize: CGSize
    /// Canvas points per image pixel — the live zoom, fed into `CanvasTransform`.
    private(set) var scale: CGFloat
    /// The **content rect's** top-left corner in canvas points, already centered or clamped.
    private(set) var origin: CGPoint
    /// The active **content bounds** in image-pixel space (ADR 0010): the crop rect for every tool, or
    /// the full image while the Crop tool is active. Fit, pan-clamp, centering, and pixel-perfect 100%
    /// all key off this rect's size, so a crop makes the editor behave as if the crop is the picture.
    /// Defaults to the full image (no crop).
    private(set) var contentRect: CGRect

    /// The editor always opens at fit (CONTEXT.md "Basic Zoom"); zoom is never persisted.
    static func opening(imagePixelSize: CGSize,
                        displayScale: CGFloat,
                        canvasSize: CGSize,
                        inset: CGFloat) -> CanvasViewport {
        var viewport = CanvasViewport(imagePixelSize: imagePixelSize,
                                      displayScale: max(displayScale, 1),
                                      inset: inset,
                                      canvasSize: canvasSize,
                                      scale: 1,
                                      origin: .zero,
                                      contentRect: CGRect(origin: .zero, size: imagePixelSize))
        viewport.scale = viewport.fitScale
        viewport.clampOrigin()
        return viewport
    }

    /// Switch the content bounds (ADR 0010) and re-fit, reusing the opening/fit path — the shell calls
    /// this when a crop commits or undoes, or when the Crop tool reveals the full image. An unchanged
    /// rect is a no-op so live zoom/pan survive every redundant sync.
    mutating func setContent(_ rect: CGRect) {
        guard rect != contentRect else { return }
        contentRect = rect
        scale = fitScale
        clampOrigin()
    }

    /// The mapping the canvas and hit-testing share at the current zoom — always full-image-pixel
    /// space (ADR 0007), since annotations keep their original coordinates under a crop. The content
    /// offset is applied by `imageOrigin`, not the transform.
    var transform: CanvasTransform {
        CanvasTransform(imagePixelSize: imagePixelSize, scale: scale)
    }

    /// The drawn size of the **content** in canvas points at the current zoom (the crop region under a
    /// crop, the full image otherwise) — the box the canvas clips to and pans within.
    var contentSize: CGSize {
        CGSize(width: contentRect.width * scale, height: contentRect.height * scale)
    }

    /// The full image's drawn size in canvas points — the frame the (still-complete) image is rendered
    /// at, even under a crop, so widening the frame reveals retained pixels.
    var imageDrawSize: CGSize { transform.canvasPointSize }

    /// Where the full image's top-left lands in canvas points: the content origin shifted back by the
    /// crop offset, so the content rect aligns to `origin` while the whole image is drawn behind it.
    var imageOrigin: CGPoint {
        CGPoint(x: origin.x - contentRect.minX * scale,
                y: origin.y - contentRect.minY * scale)
    }

    /// The zoom the header shows: 100 means pixel-perfect (one image pixel per device pixel).
    var zoomPercent: CGFloat { scale * displayScale * 100 }

    /// The fit scale for the current canvas — also the minimum zoom (fit for large captures,
    /// natural size for small ones, since fitting never enlarges past 1:1).
    var fitScale: CGFloat {
        CanvasTransform.fitting(imagePixelSize: contentRect.size,
                                displayScale: displayScale,
                                availablePointSize: usableSize).scale
    }

    /// The zoom ceiling: ~800%, i.e. eight device pixels per image pixel.
    var maxScale: CGFloat { 8 / displayScale }

    // MARK: - Zoom

    /// The discrete percentages the buttons and Cmd+Plus/Minus step through; pinch stays continuous.
    private static let zoomLadder: [CGFloat] = [25, 50, 75, 100, 150, 200, 300, 400, 600, 800]

    /// Step up to the next ladder percentage (header + / Cmd+Plus), anchored at the canvas center.
    mutating func zoomIn() {
        let next = Self.zoomLadder.first { $0 > zoomPercent + 0.5 } ?? 800
        setZoom(scale(forPercent: next), anchor: canvasCenter)
    }

    /// Step down to the previous ladder percentage (header − / Cmd+Minus); fit is the floor.
    mutating func zoomOut() {
        let next = Self.zoomLadder.last { $0 < zoomPercent - 0.5 }
        setZoom(next.map(scale(forPercent:)) ?? fitScale, anchor: canvasCenter)
    }

    /// Cmd+0: back to the centered fit the editor opened at.
    mutating func zoomToFit() {
        setZoom(fitScale, anchor: canvasCenter)
    }

    /// Cmd+1: pixel-perfect 100% — one image pixel per device pixel.
    mutating func zoomToActualSize() {
        setZoom(1 / displayScale, anchor: canvasCenter)
    }

    /// Continuous pinch zoom anchored at the pointer: the image pixel under `anchor` (canvas
    /// points) stays put, clamping permitting.
    mutating func magnify(by factor: CGFloat, anchor: CGPoint) {
        setZoom(scale * factor, anchor: anchor)
    }

    // MARK: - Panning & layout

    /// Two-finger scroll: pan by `delta` canvas points whenever the image overflows — panning is
    /// plain scrolling, no hand tool (CONTEXT.md "Basic Zoom"). Clamped to the image.
    mutating func scroll(by delta: CGSize) {
        origin = CGPoint(x: origin.x + delta.width, y: origin.y + delta.height)
        clampOrigin()
    }

    /// The canvas reports every layout change here. At fit the viewport keeps tracking fit (a
    /// window resize re-fits); once zoomed, the scale holds and only the origin re-clamps.
    mutating func canvasResized(to size: CGSize) {
        let wasAtFit = abs(scale - fitScale) < 0.0001
        canvasSize = size
        scale = wasAtFit ? fitScale : min(max(scale, fitScale), maxScale)
        clampOrigin()
    }

    // MARK: - Private

    /// Apply a new scale keeping the image point under `anchor` fixed, then clamp. Scale clamps to
    /// [fit, ~800%] — the editor can never get lost below the scale it opened at.
    private mutating func setZoom(_ newScale: CGFloat, anchor: CGPoint) {
        let clamped = min(max(newScale, fitScale), maxScale)
        let anchored = CGPoint(x: (anchor.x - origin.x) / scale,
                               y: (anchor.y - origin.y) / scale)
        scale = clamped
        origin = CGPoint(x: anchor.x - anchored.x * clamped,
                         y: anchor.y - anchored.y * clamped)
        clampOrigin()
    }

    private func scale(forPercent percent: CGFloat) -> CGFloat {
        percent / 100 / displayScale
    }

    private var canvasCenter: CGPoint {
        CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
    }

    private var usableSize: CGSize {
        CGSize(width: max(canvasSize.width - inset * 2, 1),
               height: max(canvasSize.height - inset * 2, 1))
    }

    /// Center the image on any axis it doesn't overflow; clamp the other axes so the image edge
    /// never pulls inside the inset frame. The result lands on the device-pixel grid so 100% stays
    /// truly pixel-perfect instead of straddling device pixels.
    private mutating func clampOrigin() {
        origin = CGPoint(x: clampedOrigin(origin.x, content: contentSize.width,
                                          canvas: canvasSize.width),
                         y: clampedOrigin(origin.y, content: contentSize.height,
                                          canvas: canvasSize.height))
    }

    private func clampedOrigin(_ value: CGFloat, content: CGFloat, canvas: CGFloat) -> CGFloat {
        let clamped = content <= canvas - inset * 2
            ? (canvas - content) / 2
            : min(max(value, canvas - inset - content), inset)
        return (clamped * displayScale).rounded() / displayScale
    }
}
