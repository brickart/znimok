import CoreGraphics
import CoreText
import Foundation

/// Composites the captured image and its annotations into a single bitmap at the capture's **full
/// pixel resolution** — the basis of MVP Export (Copy Image, Save PNG). The output is the screenshot
/// bounds only: no checkerboard Canvas Background, no editor padding, no chrome.
///
/// The annotations are drawn on top in their stored image-pixel coordinates (ADR 0007), in render
/// order — the **Redaction Band** first, then **Stacking Order** (back-to-front, ADR 0008) — so the
/// exported result matches the canvas exactly at the capture's full resolution. Redactions render
/// through `RedactionEffect` sampling the original screenshot, the same pure math the canvas
/// preview draws. Copy/Save call the same path.
enum EditorFlatten {
    /// Render the prepared result as a full-resolution `CGImage` of exactly the screenshot bounds,
    /// with `annotations` composited on top in render order. The editor passes its already-built
    /// per-variant `redactions` previews so export crops the exact bitmaps the canvas drew (and
    /// Copy/Save skip the full-image effect passes); standalone callers leave it empty and flatten
    /// builds whatever variants the annotations use.
    ///
    /// `rendering` is the single rough-or-crisp input (ADR 0012): `.rough` is **Hand-Drawn Style**,
    /// `.crisp` the ideal geometry kept alive for **Clean Style**. The strokes come from
    /// `RoughStroke`, the same Core value the canvas preview draws, at the capture's display scale.
    static func flatten(_ captured: CapturedImage, annotations: [Annotation] = [],
                        crop: CGRect? = nil,
                        redactions prebuilt: [RedactionEffect.Variant: RedactionEffect.Rendered] = [:],
                        rendering: RoughStroke.Rendering = .rough
    ) -> CGImage {
        let full = flattenFull(captured, annotations: annotations, redactions: prebuilt,
                               rendering: rendering)
        guard let crop else { return full }
        // Non-destructive crop (ADR 0010): render the whole screenshot — so a redaction straddling the
        // crop edge still samples the true original — then clip the result to the crop rect. A crop
        // rect is in image-pixel space (top-left origin), exactly `CGImage.cropping(to:)`'s coordinate
        // space, so off-frame annotations fall away and straddling ones clip at the edge for free.
        let bounds = CGRect(x: 0, y: 0, width: full.width, height: full.height)
        let region = crop.integral.intersection(bounds)
        guard !region.isEmpty, let cropped = full.cropping(to: region) else { return full }
        return cropped
    }

    private static func flattenFull(
        _ captured: CapturedImage, annotations: [Annotation],
        redactions prebuilt: [RedactionEffect.Variant: RedactionEffect.Rendered],
        rendering: RoughStroke.Rendering
    ) -> CGImage {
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
        // canvas, then draw the annotations on top in render order — the Redaction Band beneath
        // everything else (ADR 0008).
        let ordered = Annotation.renderOrder(annotations)
        // One full-screenshot render per effect variant in use, built from the raw capture *before*
        // anything is composited — a redaction can only ever sample the original screenshot pixels.
        let redactions = renders(for: ordered, image: image,
                                 displayScale: captured.metrics.scale, prebuilt: prebuilt)
        // Each Number Marker's digit is derived from creation order (the unordered array), never the
        // render order, so the export reads the same 1…N the canvas shows.
        let numbers = Annotation.numberSequence(annotations)

        context.saveGState()
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        for annotation in ordered {
            draw(annotation, in: context, redactions: redactions, numbers: numbers,
                 displayScale: captured.metrics.scale, rendering: rendering)
        }
        context.restoreGState()

        return context.makeImage() ?? image
    }

    /// The per-variant full-screenshot renders the redactions in `annotations` need: prebuilt ones
    /// are reused as-is (export then crops the exact bitmaps the canvas drew), missing ones are
    /// built here from a single decode of the original capture.
    private static func renders(for annotations: [Annotation], image: CGImage,
                                displayScale: CGFloat,
                                prebuilt: [RedactionEffect.Variant: RedactionEffect.Rendered]
    ) -> [RedactionEffect.Variant: RedactionEffect.Rendered] {
        let needed = Set(annotations.filter(\.isRedaction).map(\.style.redactionVariant))
        var renders = prebuilt
        var source: RedactionEffect.Source?
        for variant in needed where renders[variant] == nil {
            source = source ?? RedactionEffect.Source(image: image)
            renders[variant] = source?.rendered(for: variant, displayScale: displayScale)
        }
        return renders
    }

    private static func draw(_ annotation: Annotation, in context: CGContext,
                             redactions: [RedactionEffect.Variant: RedactionEffect.Rendered],
                             numbers: [Annotation.ID: Int],
                             displayScale: CGFloat, rendering: RoughStroke.Rendering) {
        if case .redaction(let rect) = annotation.shape {
            drawRedaction(rect, in: context, rendered: redactions[annotation.style.redactionVariant])
            return
        }
        if case .number(let center) = annotation.shape {
            drawNumberBadge(center: center, style: annotation.style,
                            digit: numbers[annotation.id] ?? 1, in: context)
            return
        }
        // Shapes that render through the rough-stroke generator (ADR 0012) draw its image-pixel
        // value 1:1; the rest keep their own drawing below.
        if let geometry = RoughStroke.geometry(for: annotation, displayScale: displayScale,
                                               rendering: rendering) {
            draw(geometry, style: annotation.style, in: context)
            return
        }
        draw(annotation, in: context)
    }

    /// Paint a `RoughStroke.Geometry`: the closed fill outline first (when the style has a fill),
    /// then every stroke subpath on top, each stroked separately with round caps and round joins —
    /// the same order and stroke style the canvas uses. The graphics state is saved and restored so
    /// the cap/join never leak into the shapes drawn after it.
    private static func draw(_ geometry: RoughStroke.Geometry, style: Annotation.Style,
                             in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        if let outline = geometry.fill, let fill = style.fillColor {
            context.setFillColor(fill.cgColor)
            context.beginPath()
            add(outline, to: context)
            context.closePath()
            context.fillPath()
        }
        context.setStrokeColor(style.strokeColor.cgColor)
        context.setLineWidth(style.strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for subpath in geometry.strokes {
            context.beginPath()
            add(subpath, to: context)
            context.strokePath()
        }
    }

    private static func add(_ subpath: RoughStroke.Subpath, to context: CGContext) {
        for segment in subpath {
            switch segment {
            case .move(let to): context.move(to: to)
            case .line(let to): context.addLine(to: to)
            case .cubic(let control1, let control2, let to):
                context.addCurve(to: to, control1: control1, control2: control2)
            }
        }
    }

    /// Draw one Number Marker badge: a filled circle in the style's primary color with the derived
    /// digit centered in an auto-contrast color (CONTEXT.md "Number Marker" — no stroke). The
    /// surrounding context is flipped into image space (y-down) while glyphs are y-up, so the digit
    /// uses the same mirror-around-the-box trick as the text path; the circle is symmetric so its fill
    /// needs none.
    private static func drawNumberBadge(center: CGPoint, style: Annotation.Style,
                                        digit: Int, in context: CGContext) {
        let diameter = style.markerSize.diameter
        let fill = style.fillColor ?? style.strokeColor
        let box = CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2,
                         width: diameter, height: diameter)

        context.setFillColor(fill.cgColor)
        context.fillEllipse(in: box)

        let string = String(digit)
        let font = systemFont(size: diameter * 0.58)
        let attributes = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: fill.contrastingDigit.cgColor
        ] as CFDictionary
        guard let attributed = CFAttributedStringCreate(nil, string as CFString, attributes) else { return }
        let line = CTLineCreateWithAttributedString(attributed)
        let bounds = CTLineGetImageBounds(line, context)

        context.saveGState()
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        // Center the glyph *ink* (image bounds, not the typographic box) in the circle. The surrounding
        // y-flip maps an image point to `textPosition.y - glyphY`, so the visual center lands at
        // `textPosition.y - bounds.midY` — solve that to `center.y` for the y origin.
        context.textPosition = CGPoint(x: center.x - bounds.midX,
                                       y: center.y + bounds.midY)
        CTLineDraw(line, context)
        context.restoreGState()
    }

    /// Draw one redaction's effect patch upright at its rect. The surrounding context is flipped
    /// into image space (y-down) while `CGContext.draw` lands images y-up, so locally mirror around
    /// the rect to counter the flip — same trick as the text path.
    private static func drawRedaction(_ rect: CGRect, in context: CGContext,
                                      rendered: RedactionEffect.Rendered?) {
        if let (drawRect, patch) = rendered?.patch(for: rect) {
            context.saveGState()
            context.interpolationQuality = .none
            context.translateBy(x: 0, y: drawRect.minY + drawRect.maxY)
            context.scaleBy(x: 1, y: -1)
            context.draw(patch, in: drawRect)
            context.restoreGState()
        } else {
            // Privacy fail-safe: if the original pixels can't be sampled, hide the region outright —
            // a solid block beats exporting readable content.
            let bounds = CGRect(x: 0, y: 0, width: context.width, height: context.height)
            let clipped = rect.intersection(bounds)
            guard !clipped.isEmpty else { return }
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            context.fill(clipped)
        }
    }

    private static func draw(_ annotation: Annotation, in context: CGContext) {
        context.setStrokeColor(annotation.style.strokeColor.cgColor)
        context.setLineWidth(annotation.style.strokeWidth)
        switch annotation.shape {
        case .rectangle(let rect):
            if let fill = annotation.style.fillColor {
                context.setFillColor(fill.cgColor)
                context.fill(rect)
            }
            context.stroke(rect)
        case .ellipse(let rect):
            // The inscribed ellipse of the bounding rect — Rectangle Fill first, stroke on top,
            // mirroring the rectangle path so the canvas preview matches the export.
            if let fill = annotation.style.fillColor {
                context.setFillColor(fill.cgColor)
                context.addEllipse(in: rect)
                context.fillPath()
            }
            context.addEllipse(in: rect)
            context.strokePath()
        case .line:
            // A Line never reaches here — it draws from its `RoughStroke.Geometry` above, rough or
            // crisp (the crisp value is the ideal headless segment, round-capped).
            break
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
        case .redaction:
            // Redactions never reach the stroke path — `drawRedaction` handles them above.
            break
        case .number:
            // Number Markers never reach the stroke path — `drawNumberBadge` handles them above.
            break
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
