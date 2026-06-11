import XCTest
import CoreGraphics

/// Unit tests for `EditorFlatten`: the export render path. Slice 1 has no annotations, so the
/// contract under test is that flatten produces a screenshot-bounds-only bitmap at the capture's
/// full pixel resolution (no checkerboard/chrome, no scaling to the window).
final class EditorFlattenTests: XCTestCase {

    func testFlattenPreservesFullPixelResolution() {
        let captured = makeCapturedImage(width: 1280, height: 720, scale: 2)

        let output = EditorFlatten.flatten(captured)

        XCTAssertEqual(output.width, 1280)
        XCTAssertEqual(output.height, 720)
    }

    func testFlattenOfTinyCaptureKeepsItsExactBounds() {
        let captured = makeCapturedImage(width: 6, height: 6, scale: 1)

        let output = EditorFlatten.flatten(captured)

        XCTAssertEqual(output.width, 6)
        XCTAssertEqual(output.height, 6)
    }

    func testFlattenCompositesAnAnnotationAtFullResolution() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let rectangle = Annotation(id: Annotation.ID(),
                                   shape: .rectangle(CGRect(x: 20, y: 20, width: 80, height: 40)),
                                   style: .default)

        let plain = EditorFlatten.flatten(captured)
        let annotated = EditorFlatten.flatten(captured, annotations: [rectangle])

        // Bounds-only at full resolution — drawing the rectangle never changes the output size.
        XCTAssertEqual(annotated.width, 200)
        XCTAssertEqual(annotated.height, 120)
        // The rectangle stroke actually lands on the bitmap, so the pixels differ from the un-annotated
        // export.
        XCTAssertNotEqual(pixels(of: plain), pixels(of: annotated))
    }

    func testFlattenCompositesAnArrowAtFullResolution() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let arrow = Annotation(id: Annotation.ID(),
                               shape: .arrow(start: CGPoint(x: 20, y: 20),
                                             end: CGPoint(x: 160, y: 90)),
                               style: .default)

        let plain = EditorFlatten.flatten(captured)
        let annotated = EditorFlatten.flatten(captured, annotations: [arrow])

        XCTAssertEqual(annotated.width, 200)
        XCTAssertEqual(annotated.height, 120)
        XCTAssertNotEqual(pixels(of: plain), pixels(of: annotated)) // the arrow lands on the bitmap
    }

    func testFlattenCompositesTextAtFullResolution() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let text = Annotation(id: Annotation.ID(),
                              shape: .text(CGRect(x: 20, y: 20, width: 120, height: 40), string: "Hello"),
                              style: .default)

        let plain = EditorFlatten.flatten(captured)
        let annotated = EditorFlatten.flatten(captured, annotations: [text])

        XCTAssertEqual(annotated.width, 200)
        XCTAssertEqual(annotated.height, 120)
        XCTAssertNotEqual(pixels(of: plain), pixels(of: annotated)) // the label lands on the bitmap
    }

    func testFlattenWithoutAnnotationsLeavesTheImageUntouched() {
        let captured = makeCapturedImage(width: 64, height: 64, scale: 1)

        let plain = EditorFlatten.flatten(captured)
        let empty = EditorFlatten.flatten(captured, annotations: [])

        XCTAssertEqual(pixels(of: plain), pixels(of: empty))
    }

    // MARK: - Per-object styles (Layer 4 Slice 3)

    func testFlattenRendersTheAnnotationsOwnColor() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)
        let rectangle = Annotation(id: Annotation.ID(),
                                   shape: .rectangle(CGRect(x: 20, y: 20, width: 80, height: 40)),
                                   style: Annotation.Style(strokeColor: blue, strokeWidth: 4, fontSize: 32))

        let output = EditorFlatten.flatten(captured, annotations: [rectangle])

        // A pixel in the middle of the left edge's stroke (width 4 centered on x=20) is blue.
        assertPixel(pixel(of: output, x: 20, y: 40), isApproximately: [0, 0, 255, 255])
    }

    func testFlattenFillsARectangleWithItsFillColor() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
        var style = Annotation.Style.default
        style.fillColor = green
        let rectangle = Annotation(id: Annotation.ID(),
                                   shape: .rectangle(CGRect(x: 20, y: 20, width: 80, height: 40)),
                                   style: style)

        let output = EditorFlatten.flatten(captured, annotations: [rectangle])

        assertPixel(pixel(of: output, x: 60, y: 40), isApproximately: [0, 255, 0, 255]) // interior filled
    }

    func testFlattenLeavesTheInteriorUntouchedWithoutAFill() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let rectangle = Annotation(id: Annotation.ID(),
                                   shape: .rectangle(CGRect(x: 20, y: 20, width: 80, height: 40)),
                                   style: .default) // fill defaults to None

        let plain = EditorFlatten.flatten(captured)
        let annotated = EditorFlatten.flatten(captured, annotations: [rectangle])

        XCTAssertEqual(pixel(of: annotated, x: 60, y: 40), pixel(of: plain, x: 60, y: 40))
    }

    // MARK: - Manual Redaction (ADR 0008)

    func testRedactionPixelatesItsRegionInTheExport() {
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 1)
        let hidden = redaction(CGRect(x: 0, y: 0, width: 32, height: 32))

        let plain = EditorFlatten.flatten(captured)
        let redacted = EditorFlatten.flatten(captured, annotations: [hidden])

        XCTAssertEqual(redacted.width, 64)
        XCTAssertEqual(redacted.height, 64)
        XCTAssertNotEqual(pixels(of: plain), pixels(of: redacted)) // the effect lands on the bitmap
    }

    func testExportIsIdenticalWhetherTheArrowOrTheRedactionCameFirst() {
        // The Redaction Band makes export order-insensitive: the redaction renders beneath and never
        // samples the arrow, so invisible creation order can never change the prepared image.
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 1)
        let arrow = Annotation(id: Annotation.ID(),
                               shape: .arrow(start: CGPoint(x: 4, y: 4), end: CGPoint(x: 60, y: 60)),
                               style: .default)
        let hidden = redaction(CGRect(x: 8, y: 8, width: 40, height: 40))

        let arrowFirst = EditorFlatten.flatten(captured, annotations: [arrow, hidden])
        let redactionFirst = EditorFlatten.flatten(captured, annotations: [hidden, arrow])

        XCTAssertEqual(pixels(of: arrowFirst), pixels(of: redactionFirst))
    }

    func testRedactionSamplesOnlyTheOriginalScreenshotNeverAnnotations() {
        // On a uniform screenshot, pixelating the original is invisible (every cell averages to the
        // same color). If the effect sampled the composite instead, the rectangle's stroke would
        // smear into the redacted region and the outputs would differ.
        let captured = makeCapturedImage(width: 64, height: 64, scale: 1)
        let box = Annotation(id: Annotation.ID(),
                             shape: .rectangle(CGRect(x: 16, y: 16, width: 24, height: 24)),
                             style: .default)
        let hidden = redaction(CGRect(x: 8, y: 8, width: 48, height: 48))

        let withRedaction = EditorFlatten.flatten(captured, annotations: [box, hidden])
        let withoutRedaction = EditorFlatten.flatten(captured, annotations: [box])

        XCTAssertEqual(pixels(of: withRedaction), pixels(of: withoutRedaction))
    }

    func testExportRendersRedactionsThroughTheSharedRedactionEffectMath() {
        // The flattened region must be byte-identical to RedactionEffect's own patch — the same pure
        // math the canvas preview draws — so "looks hidden on canvas" and "is hidden in the export"
        // are structurally the same thing.
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 2)
        let rect = CGRect(x: 4, y: 4, width: 40, height: 24)

        let exported = EditorFlatten.flatten(captured, annotations: [redaction(rect)])
        let cellSize = RedactionEffect.cellSize(for: RedactionEffect.defaultStrength, displayScale: 2)
        let patch = RedactionEffect.Source(image: captured.cgImage)!.patch(for: rect, cellSize: cellSize)!

        let exportedPixels = pixels(of: exported)
        let patchPixels = pixels(of: patch.image)
        for y in 0..<Int(patch.rect.height) {
            for x in 0..<Int(patch.rect.width) {
                let exportedOffset = ((y + Int(patch.rect.minY)) * 64 + x + Int(patch.rect.minX)) * 4
                let patchOffset = (y * patch.image.width + x) * 4
                XCTAssertEqual(Array(exportedPixels[exportedOffset..<exportedOffset + 4]),
                               Array(patchPixels[patchOffset..<patchOffset + 4]),
                               "redacted pixel (\(x), \(y)) differs between export and RedactionEffect")
            }
        }
    }

    func testRedactedCellsAreUniformInTheExportSoNothingIsRecoverable() {
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 1)
        let cell = Int(RedactionEffect.cellSize(for: .strong, displayScale: 1))
        let exported = EditorFlatten.flatten(captured,
                                             annotations: [redaction(CGRect(x: 0, y: 0,
                                                                            width: cell, height: cell))])

        let exportedPixels = pixels(of: exported)
        let first = Array(exportedPixels[0..<4])
        for y in 0..<cell {
            for x in 0..<cell {
                let offset = (y * 64 + x) * 4
                XCTAssertEqual(Array(exportedPixels[offset..<offset + 4]), first,
                               "pixel (\(x), \(y)) leaks structure inside its cell")
            }
        }
    }

    func testFlattenWithAPrebuiltPixelatedIsByteIdenticalToTheStandalonePath() {
        // The editor hands its already-built preview to flatten so Copy/Save reuse the exact bitmap
        // the canvas drew; supplying it must change nothing about the output.
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 2)
        let annotations = [redaction(CGRect(x: 8, y: 8, width: 40, height: 40))]
        let cellSize = RedactionEffect.cellSize(for: RedactionEffect.defaultStrength, displayScale: 2)
        let prebuilt = RedactionEffect.Source(image: captured.cgImage)!.pixelated(cellSize: cellSize)!

        let withPrebuilt = EditorFlatten.flatten(captured, annotations: annotations,
                                                 redactions: prebuilt)
        let standalone = EditorFlatten.flatten(captured, annotations: annotations)

        XCTAssertEqual(pixels(of: withPrebuilt), pixels(of: standalone))
    }

    // MARK: - Helpers

    private func redaction(_ rect: CGRect) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .redaction(rect), style: .default)
    }

    /// A capture with 1px alternating stripes — high-frequency content that any sampling or
    /// orientation mistake in the redaction path would visibly scramble.
    private func makeStripedCapturedImage(width: Int, height: Int, scale: CGFloat) -> CapturedImage {
        let context = CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        for x in stride(from: 0, to: width, by: 2) {
            context.fill(CGRect(x: x, y: 0, width: 1, height: height))
        }
        let image = context.makeImage()!
        let metrics = CapturedImageMetrics(pixelWidth: width, pixelHeight: height, scale: scale)
        return CapturedImage(cgImage: image, metrics: metrics)
    }

    /// Per-channel comparison with headroom for the color-space conversion the draw pipeline applies
    /// (the annotation's sRGB color lands in the capture's device color space slightly shifted).
    private func assertPixel(_ actual: [UInt8], isApproximately expected: [UInt8],
                             tolerance: Int = 60, file: StaticString = #filePath, line: UInt = #line) {
        for (a, e) in zip(actual, expected) {
            XCTAssertLessThanOrEqual(abs(Int(a) - Int(e)), tolerance,
                                     "\(actual) is not close to \(expected)", file: file, line: line)
        }
    }

    /// The RGBA bytes of one pixel at image coordinates (y-down, matching annotation space).
    private func pixel(of image: CGImage, x: Int, y: Int) -> [UInt8] {
        let offset = (y * image.width + x) * 4
        return Array(pixels(of: image)[offset..<offset + 4])
    }

    private func pixels(of image: CGImage) -> [UInt8] {
        let width = image.width, height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(
            data: &data, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return data
    }

    private func makeCapturedImage(width: Int, height: Int, scale: CGFloat) -> CapturedImage {
        let context = CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = context.makeImage()!
        let metrics = CapturedImageMetrics(pixelWidth: width, pixelHeight: height, scale: scale)
        return CapturedImage(cgImage: image, metrics: metrics)
    }
}
