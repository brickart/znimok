import AppKit
import SwiftUI
import XCTest

/// Pins the "no reflow on commit" promise (CONTEXT.md "Playpen Sans"): a Text label's glyphs land on
/// the same pixels in the inline field while typing, in the committed canvas `Text`, and in the export.
///
/// Each rendering is rasterized for real — the export through `EditorFlatten`, the canvas through
/// `GraphicsContext.drawAnnotationText` in an `ImageRenderer`, the field as a focused
/// `AnnotationTextField` whose field editor draws the glyphs — and the ink bounds compared. The canvas
/// and field render at 4 px/pt and the export at 4× the font size, which is the app's own mapping at a
/// canvas scale of ¼ (`canvasPoint = imagePixel × scale`), so all three share one pixel grid.
@MainActor
final class AnnotationTextPlacementTests: XCTestCase {
    private let pixelsPerPoint: CGFloat = 4
    private let canvasSize = CGSize(width: 200, height: 60)
    private let string = "Hзнімок"
    /// One raster pixel at 4 px/pt — a quarter point. The pre-fix field sat 2pt (8 px) right and up
    /// to ½pt (2 px) off vertically.
    private let tolerance = 1

    /// In both styles — Playpen Sans (Hand-Drawn Style) and the system face (Clean Style) — with the
    /// field re-fonted from the *other* style mid-edit, as toggling Clean Style with a label open does.
    func testFieldCanvasAndExportPlaceTheFirstGlyphIdentically() throws {
        for rendering: RoughStroke.Rendering in [.rough, .crisp] {
            try assertGlyphsPlacedIdentically(rendering: rendering)
        }
    }

    /// The field editor's line-fragment padding the placement compensates for is AppKit's real value.
    func testFieldEditorPaddingMatchesAppKit() throws {
        let (window, field) = focusedField(pointSize: 13, rendering: .rough)
        defer { window.close() }
        let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
        XCTAssertEqual(editor.textContainer?.lineFragmentPadding, AnnotationTextPlacement.fieldEditorPadding)
    }

    private func assertGlyphsPlacedIdentically(rendering: RoughStroke.Rendering) throws {
        for pointSize: CGFloat in [11, 13, 15, 24] {
            let box = CGRect(x: 10, y: 10, width: 150, height: 40) // canvas points
            let baseline = AnnotationFont.firstBaseline(
                in: box.applying(CGAffineTransform(scaleX: pixelsPerPoint, y: pixelsPerPoint)),
                fontSize: pointSize * pixelsPerPoint, rendering: rendering)
            let canvasBaseline = CGPoint(x: baseline.x / pixelsPerPoint, y: baseline.y / pixelsPerPoint)

            let export = try XCTUnwrap(inkBounds(exportImage(box: box, pointSize: pointSize,
                                                             rendering: rendering)))
            let canvas = try XCTUnwrap(inkBounds(canvasImage(baseline: canvasBaseline, pointSize: pointSize,
                                                             rendering: rendering)))
            let field = try XCTUnwrap(inkBounds(fieldImage(baseline: canvasBaseline, pointSize: pointSize,
                                                           rendering: rendering)))

            let at = "at \(pointSize)pt \(rendering)"
            for (name, rendered) in [("canvas", canvas), ("field", field)] {
                XCTAssertLessThanOrEqual(abs(rendered.minX - export.minX), tolerance,
                                         "\(name) left edge \(at): \(rendered) vs export \(export)")
                XCTAssertLessThanOrEqual(abs(rendered.minY - export.minY), tolerance,
                                         "\(name) glyph top \(at): \(rendered) vs export \(export)")
                XCTAssertLessThanOrEqual(abs(rendered.maxY - export.maxY), tolerance,
                                         "\(name) glyph bottom \(at): \(rendered) vs export \(export)")
                XCTAssertLessThanOrEqual(abs(rendered.maxX - export.maxX), tolerance,
                                         "\(name) right edge \(at): \(rendered) vs export \(export)")
            }
        }
    }

    // MARK: - Renderers

    private func exportImage(box: CGRect, pointSize: CGFloat, rendering: RoughStroke.Rendering) -> CGImage {
        let width = Int(canvasSize.width * pixelsPerPoint), height = Int(canvasSize.height * pixelsPerPoint)
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let captured = CapturedImage(cgImage: context.makeImage()!,
                                     metrics: CapturedImageMetrics(pixelWidth: width, pixelHeight: height, scale: 1))
        var style = Annotation.Style.default
        style.strokeColor = RGBAColor(red: 1, green: 1, blue: 1, alpha: 1)
        style.fontSize = pointSize * pixelsPerPoint
        let label = Annotation(id: Annotation.ID(),
                               shape: .text(box.applying(CGAffineTransform(scaleX: pixelsPerPoint, y: pixelsPerPoint)),
                                            string: string),
                               style: style)
        return EditorFlatten.flatten(captured, annotations: [label], rendering: rendering)
    }

    private func canvasImage(baseline: CGPoint, pointSize: CGFloat, rendering: RoughStroke.Rendering) -> CGImage {
        let text = string
        let view = Canvas { context, _ in
            context.drawAnnotationText(text, color: .white, pointSize: pointSize, firstBaseline: baseline,
                                       rendering: rendering)
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = pixelsPerPoint
        return renderer.cgImage!
    }

    private func fieldImage(baseline: CGPoint, pointSize: CGFloat, rendering: RoughStroke.Rendering) -> CGImage {
        // The app's order: the field joins the window (and claims focus) at its initial size, the canvas
        // lays it out afterwards, and a Size pick or a Clean Style toggle re-fonts it mid-edit — the
        // field editor must follow.
        let (window, field) = focusedField(pointSize: pointSize * 2,
                                           rendering: rendering == .rough ? .crisp : .rough)
        defer { window.close() }
        field.apply(pointSize: pointSize, color: .white, rendering: rendering)
        let font = field.font!
        let origin = AnnotationTextPlacement.fieldOrigin(forFirstBaseline: baseline, font: font)
        field.frame = CGRect(origin: origin, size: CGSize(width: 180, height: field.intrinsicContentSize.height))
        let container = window.contentView!
        container.layoutSubtreeIfNeeded()
        container.displayIfNeeded()

        let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                   pixelsWide: Int(canvasSize.width * pixelsPerPoint),
                                   pixelsHigh: Int(canvasSize.height * pixelsPerPoint),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = canvasSize
        container.cacheDisplay(in: container.bounds, to: rep)
        return rep.cgImage!
    }

    /// A focused `AnnotationTextField` showing `string` in white, caret and selection hidden, in a
    /// borderless offscreen window with a y-down content view like the SwiftUI canvas.
    private func focusedField(pointSize: CGFloat,
                              rendering: RoughStroke.Rendering) -> (NSWindow, AnnotationTextField) {
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: canvasSize), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = FlippedView(frame: CGRect(origin: .zero, size: canvasSize))
        let field = AnnotationTextField(text: string)
        field.translatesAutoresizingMaskIntoConstraints = true
        field.apply(pointSize: pointSize, color: .white, rendering: rendering)
        window.contentView!.addSubview(field) // claims first responder on joining the window
        if let editor = field.currentEditor() as? NSTextView {
            editor.selectedRange = NSRange(location: 0, length: 0)
            editor.insertionPointColor = .clear
        }
        return (window, field)
    }

    // MARK: - Ink

    private struct InkBounds: CustomStringConvertible {
        var minX: Int, minY: Int, maxX: Int, maxY: Int
        var description: String { "(\(minX), \(minY))–(\(maxX), \(maxY))" }
    }

    /// The pixel bounds (y down) of every pixel more than half covered by glyph ink. The export draws
    /// white on black and the canvas/field white on clear, so the red channel is coverage in all three.
    private func inkBounds(_ image: CGImage) -> InkBounds? {
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var bounds: InkBounds?
        for row in 0..<height {
            for column in 0..<width where bytes[(row * width + column) * 4] > 127 {
                if var found = bounds {
                    found.minX = min(found.minX, column); found.maxX = max(found.maxX, column)
                    found.minY = min(found.minY, row); found.maxY = max(found.maxY, row)
                    bounds = found
                } else {
                    bounds = InkBounds(minX: column, minY: row, maxX: column, maxY: row)
                }
            }
        }
        return bounds
    }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
