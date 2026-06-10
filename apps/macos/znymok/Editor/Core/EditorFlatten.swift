import CoreGraphics
import CoreText
import Foundation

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
        case .text(let box, let string):
            drawText(string, in: box, style: annotation.style, context: context)
        }
    }

    /// Draw a Text label upright at the capture's full resolution. The surrounding context is flipped
    /// into image space (y-down); CoreText glyphs are defined y-up, so a `(1, -1)` text matrix counters
    /// the flip and the baseline sits at the box top plus the font's ascent. Mirrors the live canvas.
    private static func drawText(_ string: String, in box: CGRect,
                                 style: Annotation.Style, context: CGContext) {
        guard !string.isEmpty else { return }
        let font = systemFont(size: style.fontSize)
        let attributes = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: style.strokeColor.cgColor
        ] as CFDictionary
        guard let attributed = CFAttributedStringCreate(nil, string as CFString, attributes) else { return }
        let line = CTLineCreateWithAttributedString(attributed)

        context.saveGState()
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: box.minX, y: box.minY + CTFontGetAscent(font))
        CTLineDraw(line, context)
        context.restoreGState()
    }

    /// The semibold system font at `size`, matching the weight the live canvas and on-canvas field draw
    /// so the exported label reads identically to the preview. Falls back to plain system/Helvetica.
    private static func systemFont(size: CGFloat) -> CTFont {
        let base = CTFontCreateUIFontForLanguage(.system, size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        let traits = [kCTFontWeightTrait: NSNumber(value: 0.3)] as CFDictionary // ≈ semibold
        let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontTraitsAttribute: traits] as CFDictionary)
        return CTFontCreateCopyWithAttributes(base, size, nil, descriptor)
    }
}
