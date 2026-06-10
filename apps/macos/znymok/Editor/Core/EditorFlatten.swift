import CoreGraphics

/// Composites the captured image and its annotations into a single bitmap at the capture's **full
/// pixel resolution** — the basis of MVP Export (Copy Image, Save PNG). The output is the screenshot
/// bounds only: no checkerboard Canvas Background, no editor padding, no chrome.
///
/// The annotations are drawn on top in their stored image-pixel coordinates (ADR 0007), in
/// **Stacking Order** (back-to-front), so the exported result matches the canvas exactly at the
/// capture's full resolution. Copy/Save call the same path.
enum EditorFlatten {
    /// Render the prepared result as a full-resolution `CGImage` of exactly the screenshot bounds,
    /// with `annotations` composited on top in Stacking Order.
    static func flatten(_ captured: CapturedImage, annotations: [Annotation] = []) -> CGImage {
        let image = captured.cgImage
        let width = image.width
        let height = image.height
        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            // A context should always be creatable for a captured image; fall back to the raw image
            // rather than crashing the export path.
            return image
        }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        // Annotation geometry is image-pixel space with a top-left origin (y-down); the bitmap
        // context is y-up. Flip into image space so the rectangle lands exactly where it sits on the
        // canvas, then draw the ordered annotations on top.
        context.saveGState()
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        for annotation in annotations {
            draw(annotation, in: context)
        }
        context.restoreGState()

        return context.makeImage() ?? image
    }

    private static func draw(_ annotation: Annotation, in context: CGContext) {
        context.setStrokeColor(annotation.style.strokeColor.cgColor)
        context.setLineWidth(annotation.style.strokeWidth)
        switch annotation.shape {
        case .rectangle(let rect):
            context.stroke(rect)
        case .arrow(let start, let end):
            // Shaft plus an open "V" head, rounded so the join reads cleanly — the same geometry the
            // live canvas draws (`EditorCanvasView`), here at the capture's full resolution.
            let head = AnnotationGeometry.arrowheadMetrics(strokeWidth: annotation.style.strokeWidth)
            let (left, right) = AnnotationGeometry.arrowheadWings(from: start, to: end,
                                                                 length: head.length, width: head.width)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.beginPath()
            context.move(to: start); context.addLine(to: end)
            context.move(to: left); context.addLine(to: end); context.addLine(to: right)
            context.strokePath()
        }
    }
}
