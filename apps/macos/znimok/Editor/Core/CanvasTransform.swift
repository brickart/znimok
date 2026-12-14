import CoreGraphics

/// Maps the captured image's native **pixel** coordinates (ADR 0007) to on-canvas **points** and
/// back. Annotations store geometry in image pixels; the canvas owns this single transform so
/// drawing and pointer hit-testing share one mapping.
///
/// Today it carries only the **fit-scale** — the factor that shrinks a large capture down to the
/// editor window while leaving a small capture at ~1:1. Interactive zoom slots into the same `scale`
/// later without rewriting a single stored coordinate, which is exactly why Layer 3 defers zoom.
struct CanvasTransform: Equatable {
    /// The captured image's size in real pixels.
    let imagePixelSize: CGSize
    /// Canvas points per image pixel. A Retina capture shown 1:1 has `scale == 1 / displayScale`.
    let scale: CGFloat

    /// The image's drawn size in canvas points at this scale.
    var canvasPointSize: CGSize {
        CGSize(width: imagePixelSize.width * scale, height: imagePixelSize.height * scale)
    }

    /// Image pixel → canvas point (for drawing an annotation).
    func canvasPoint(fromImagePixel pixel: CGPoint) -> CGPoint {
        CGPoint(x: pixel.x * scale, y: pixel.y * scale)
    }

    /// Canvas point → image pixel (for hit-testing a pointer event).
    func imagePixel(fromCanvasPoint point: CGPoint) -> CGPoint {
        CGPoint(x: point.x / scale, y: point.y / scale)
    }

    /// The fit-scale transform for a capture: the image's natural point size is `pixels ÷ displayScale`
    /// (so a Retina shot opens at its on-screen point size, not double), shrunk to fit
    /// `availablePointSize` but **never enlarged past 1:1** — a tiny capture stays crisp rather than
    /// blowing up to fill the window.
    static func fitting(imagePixelSize: CGSize,
                        displayScale: CGFloat,
                        availablePointSize: CGSize) -> CanvasTransform {
        let displayScale = max(displayScale, 1)
        let naturalWidth = imagePixelSize.width / displayScale
        let naturalHeight = imagePixelSize.height / displayScale
        let fit = min(availablePointSize.width / naturalWidth,
                      availablePointSize.height / naturalHeight,
                      1)
        return CanvasTransform(imagePixelSize: imagePixelSize, scale: fit / displayScale)
    }
}
