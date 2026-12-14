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

    func testFlattenCompositesALineAtFullResolution() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let line = Annotation(id: Annotation.ID(),
                              shape: .line(start: CGPoint(x: 20, y: 20), end: CGPoint(x: 160, y: 90)),
                              style: .default)

        let plain = EditorFlatten.flatten(captured)
        let annotated = EditorFlatten.flatten(captured, annotations: [line])

        XCTAssertEqual(annotated.width, 200)
        XCTAssertEqual(annotated.height, 120)
        XCTAssertNotEqual(pixels(of: plain), pixels(of: annotated)) // the segment lands on the bitmap
    }

    func testFlattenCompositesAnEllipseAtFullResolution() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let oval = Annotation(id: Annotation.ID(),
                              shape: .ellipse(CGRect(x: 20, y: 20, width: 80, height: 40)),
                              style: .default)

        let plain = EditorFlatten.flatten(captured)
        let annotated = EditorFlatten.flatten(captured, annotations: [oval])

        XCTAssertEqual(annotated.width, 200)
        XCTAssertEqual(annotated.height, 120)
        XCTAssertNotEqual(pixels(of: plain), pixels(of: annotated)) // the ellipse stroke lands
    }

    func testFlattenFillsAnEllipseWithItsFillColorButLeavesItsCornersUntouched() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
        var style = Annotation.Style.default
        style.fillColor = green
        let oval = Annotation(id: Annotation.ID(),
                              shape: .ellipse(CGRect(x: 20, y: 20, width: 80, height: 40)),
                              style: style)

        let plain = EditorFlatten.flatten(captured)
        // Crisp: the assertions below are exact pixels of the ideal ellipse (the rough Ellipse's
        // fill has its own tests under "Rough Ellipse").
        let output = EditorFlatten.flatten(captured, annotations: [oval], rendering: .crisp)

        // Center sits inside the inscribed ellipse → filled green.
        assertPixel(pixel(of: output, x: 60, y: 40), isApproximately: [0, 255, 0, 255])
        // The bounding-box corner is outside the ellipse → the original capture shows through.
        XCTAssertEqual(pixel(of: output, x: 22, y: 22), pixel(of: plain, x: 22, y: 22))
    }

    func testALineExportsWithoutAnArrowhead() {
        // A Line is an Arrow with no head: an arrow paints extra "V" pixels near its tip that a line
        // never does, so the two exports must differ around the end.
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let from = CGPoint(x: 20, y: 60), to = CGPoint(x: 160, y: 60)
        let line = Annotation(id: Annotation.ID(), shape: .line(start: from, end: to), style: .default)
        let arrow = Annotation(id: Annotation.ID(), shape: .arrow(start: from, end: to), style: .default)

        let lineOutput = EditorFlatten.flatten(captured, annotations: [line])
        let arrowOutput = EditorFlatten.flatten(captured, annotations: [arrow])

        XCTAssertNotEqual(pixels(of: lineOutput), pixels(of: arrowOutput))
    }

    // MARK: - Number Marker badges (Layer 5 Slice 2)

    func testFlattenCompositesANumberBadgeAtFullResolution() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let badge = numberBadge(at: CGPoint(x: 100, y: 60))

        let plain = EditorFlatten.flatten(captured)
        let annotated = EditorFlatten.flatten(captured, annotations: [badge])

        XCTAssertEqual(annotated.width, 200)
        XCTAssertEqual(annotated.height, 120)
        XCTAssertNotEqual(pixels(of: plain), pixels(of: annotated)) // the badge lands on the bitmap
    }

    func testNumberBadgeFillsItsCircleWithItsFillColor() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
        var style = Annotation.Style.numberDefault
        style.fillColor = green
        let badge = Annotation(id: Annotation.ID(), shape: .number(center: CGPoint(x: 100, y: 60)),
                               style: style)

        let output = EditorFlatten.flatten(captured, annotations: [badge])

        // A point inside the medium circle (radius 20) but off the narrow "1" glyph → filled green.
        assertPixel(pixel(of: output, x: 86, y: 60), isApproximately: [0, 255, 0, 255])
        // A bounding-box corner is outside the circle → the original capture shows through.
        XCTAssertEqual(pixel(of: output, x: 82, y: 42),
                       pixel(of: EditorFlatten.flatten(captured), x: 82, y: 42))
    }

    func testNumberBadgeDigitsFollowCreationOrder() {
        // Two same-styled badges differ only by their derived digit ("1" vs "2"), so their regions
        // must not be byte-identical — the creation-order number actually reaches the export.
        let captured = makeCapturedImage(width: 200, height: 120, scale: 1)
        let first = numberBadge(at: CGPoint(x: 50, y: 60))
        let second = numberBadge(at: CGPoint(x: 150, y: 60))

        let output = EditorFlatten.flatten(captured, annotations: [first, second])

        XCTAssertNotEqual(badgeRegion(of: output, around: CGPoint(x: 50, y: 60)),
                          badgeRegion(of: output, around: CGPoint(x: 150, y: 60)))
    }

    func testNumberBadgeDigitUsesAnAutoContrastColor() {
        // A near-white badge must paint a dark digit (and vice versa) so the number always reads —
        // the glyph region of a white badge holds clearly dark pixels.
        let captured = makeCapturedImage(width: 120, height: 120, scale: 1)
        let white = RGBAColor(red: 1, green: 1, blue: 1, alpha: 1)
        var style = Annotation.Style.numberDefault
        style.fillColor = white
        style.markerSize = .large
        let badge = Annotation(id: Annotation.ID(), shape: .number(center: CGPoint(x: 60, y: 60)),
                               style: style)

        let output = EditorFlatten.flatten(captured, annotations: [badge])

        // Scan the badge's core for the darkest pixel — the auto-contrast digit on a white fill.
        var darkest = 255
        for y in 50...70 {
            for x in 50...70 {
                darkest = min(darkest, Int(pixel(of: output, x: x, y: y)[0]))
            }
        }
        XCTAssertLessThan(darkest, 80, "a white badge should carry a dark, legible digit")
    }

    // MARK: - Per-object styles (Layer 4 Slice 3)

    func testFlattenRendersTheAnnotationsOwnColor() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)
        let rectangle = Annotation(id: Annotation.ID(),
                                   shape: .rectangle(CGRect(x: 20, y: 20, width: 80, height: 40)),
                                   style: Annotation.Style(strokeColor: blue, strokeWidth: 4, fontSize: 32))

        // Crisp, so the stroke sits exactly on the ideal edge whatever the annotation's identity.
        let output = EditorFlatten.flatten(captured, annotations: [rectangle], rendering: .crisp)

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

    func testFlattenRendersTheAnnotationsOwnStrokeWidth() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        var style = Annotation.Style.default
        style.strokeWidth = 12
        let wide = Annotation(id: Annotation.ID(),
                              shape: .rectangle(CGRect(x: 20, y: 20, width: 80, height: 40)),
                              style: style)
        let medium = Annotation(id: Annotation.ID(),
                                shape: .rectangle(CGRect(x: 20, y: 20, width: 80, height: 40)),
                                style: .default) // width 4

        // Crisp, so the strokes sit exactly on the ideal edge whatever the annotations' identities.
        let wideOutput = EditorFlatten.flatten(captured, annotations: [wide], rendering: .crisp)
        let mediumOutput = EditorFlatten.flatten(captured, annotations: [medium], rendering: .crisp)

        // 5px inside the left edge: within a 12-wide stroke centered on x=20, outside a 4-wide one.
        assertPixel(pixel(of: wideOutput, x: 25, y: 40),
                    isApproximately: [255, 100, 80, 255]) // the orange-red stroke landed there
        XCTAssertEqual(pixel(of: mediumOutput, x: 25, y: 40),
                       pixel(of: EditorFlatten.flatten(captured), x: 25, y: 40))
    }

    func testFlattenRendersTheLabelsOwnTextSize() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        var small = Annotation.Style.default
        small.fontSize = 22
        var large = Annotation.Style.default
        large.fontSize = 44
        let box = CGRect(x: 10, y: 10, width: 160, height: 60)

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let smallDiff = differingBytes(pixels(of: EditorFlatten.flatten(
            captured, annotations: [Annotation(id: Annotation.ID(),
                                               shape: .text(box, string: "Hello"), style: small)])),
                                       from: plain)
        let largeDiff = differingBytes(pixels(of: EditorFlatten.flatten(
            captured, annotations: [Annotation(id: Annotation.ID(),
                                               shape: .text(box, string: "Hello"), style: large)])),
                                       from: plain)

        // A larger size paints more glyph pixels — the style actually drives the exported label.
        XCTAssertGreaterThan(largeDiff, smallDiff)
        XCTAssertGreaterThan(smallDiff, 0)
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

        assertRegion(of: exported, matches: patch)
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

    func testFlattenWithAPrebuiltRenderIsByteIdenticalToTheStandalonePath() {
        // The editor hands its already-built previews to flatten so Copy/Save reuse the exact
        // bitmaps the canvas drew; supplying them must change nothing about the output.
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 2)
        let annotations = [redaction(CGRect(x: 8, y: 8, width: 40, height: 40))]
        let variant = RedactionEffect.Variant(mode: .pixelate, strength: .strong)
        let prebuilt = RedactionEffect.Source(image: captured.cgImage)!
            .rendered(for: variant, displayScale: 2)!

        let withPrebuilt = EditorFlatten.flatten(captured, annotations: annotations,
                                                 redactions: [variant: prebuilt])
        let standalone = EditorFlatten.flatten(captured, annotations: annotations)

        XCTAssertEqual(pixels(of: withPrebuilt), pixels(of: standalone))
    }

    // MARK: - Redaction mode & strength (Layer 4 Slice 4)

    func testBlurRedactionExportsExactlyTheSharedBlurMath() {
        // Blur's "hides in export exactly as previewed" guarantee: the flattened region is
        // byte-identical to RedactionEffect's own blur render — the same crop the canvas draws.
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 2)
        let rect = CGRect(x: 4, y: 4, width: 40, height: 24)
        let variant = RedactionEffect.Variant(mode: .blur, strength: .medium)

        let exported = EditorFlatten.flatten(
            captured, annotations: [redaction(rect, mode: .blur, strength: .medium)])
        let patch = RedactionEffect.Source(image: captured.cgImage)!
            .rendered(for: variant, displayScale: 2)!.patch(for: rect)!

        assertRegion(of: exported, matches: patch)
    }

    func testEachRedactionExportsThroughItsOwnModeAndStrength() {
        // Two redactions with different variants in one export: each region must match its own
        // effect math — per-annotation styles, not one shared default.
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 1)
        let lightRect = CGRect(x: 0, y: 0, width: 24, height: 24)
        let blurRect = CGRect(x: 32, y: 32, width: 24, height: 24)
        let source = RedactionEffect.Source(image: captured.cgImage)!

        let exported = EditorFlatten.flatten(captured, annotations: [
            redaction(lightRect, mode: .pixelate, strength: .light),
            redaction(blurRect, mode: .blur, strength: .strong)
        ])

        assertRegion(of: exported,
                     matches: source.rendered(for: .init(mode: .pixelate, strength: .light),
                                              displayScale: 1)!.patch(for: lightRect)!)
        assertRegion(of: exported,
                     matches: source.rendered(for: .init(mode: .blur, strength: .strong),
                                              displayScale: 1)!.patch(for: blurRect)!)
    }

    // MARK: - Crop (Layer 5 Slice 3, ADR 0010)

    func testCropExportsExactlyTheCroppedRegionBounds() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 1)

        let output = EditorFlatten.flatten(captured, crop: CGRect(x: 40, y: 20, width: 80, height: 60))

        // Export bounds are the crop rect, not the full image (ADR 0010).
        XCTAssertEqual(output.width, 80)
        XCTAssertEqual(output.height, 60)
    }

    func testCropOmitsAnnotationsOutsideTheFrame() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 1)
        let crop = CGRect(x: 0, y: 0, width: 60, height: 60)
        // A rectangle that sits wholly outside the crop is hidden, not deleted — the cropped export
        // is byte-identical to the un-annotated crop.
        let outside = Annotation(id: Annotation.ID(),
                                 shape: .rectangle(CGRect(x: 110, y: 80, width: 40, height: 20)),
                                 style: .default)

        let plain = EditorFlatten.flatten(captured, crop: crop)
        let withOutside = EditorFlatten.flatten(captured, annotations: [outside], crop: crop)

        XCTAssertEqual(pixels(of: plain), pixels(of: withOutside))
    }

    func testCropKeepsAnnotationsInsideTheFrame() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 1)
        let crop = CGRect(x: 0, y: 0, width: 80, height: 80)
        let inside = Annotation(id: Annotation.ID(),
                                shape: .rectangle(CGRect(x: 10, y: 10, width: 40, height: 40)),
                                style: .default)

        let plain = EditorFlatten.flatten(captured, crop: crop)
        let withInside = EditorFlatten.flatten(captured, annotations: [inside], crop: crop)

        XCTAssertNotEqual(pixels(of: plain), pixels(of: withInside)) // the rectangle lands in the crop
    }

    func testRedactionStraddlingTheCropEdgeStillHidesTheOriginalPixels() {
        // A redaction crossing the crop's right edge must still hide the original pixels in the part
        // that survives the crop — cropping never weakens privacy (ADR 0008 + ADR 0010).
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 1)
        let crop = CGRect(x: 0, y: 0, width: 32, height: 64)
        let hidden = redaction(CGRect(x: 16, y: 0, width: 32, height: 64)) // crosses x = 32

        let exported = EditorFlatten.flatten(captured, annotations: [hidden], crop: crop)
        let plainCrop = EditorFlatten.flatten(captured, crop: crop)
        // Reference: redact the whole original, then crop — the redaction samples the true original
        // regardless of the frame, so the surviving strip is hidden the same way.
        let expected = EditorFlatten.flatten(captured, annotations: [hidden])
            .cropping(to: CGRect(x: 0, y: 0, width: 32, height: 64))!

        XCTAssertEqual(exported.width, 32)
        XCTAssertEqual(exported.height, 64)
        XCTAssertEqual(pixels(of: exported), pixels(of: expected)) // hidden from the original pixels
        XCTAssertNotEqual(pixels(of: exported), pixels(of: plainCrop)) // the effect actually landed
    }

    // MARK: - Hand-Drawn Style (ADR 0012)

    func testARoughLineExportDiffersFromTheCrispExport() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let line = roughLine(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let rough = EditorFlatten.flatten(captured, annotations: [line], rendering: .rough)
        let crisp = EditorFlatten.flatten(captured, annotations: [line], rendering: .crisp)

        XCTAssertNotEqual(pixels(of: rough), pixels(of: crisp))
        // Hand-Drawn Style is what export produces unless told otherwise.
        XCTAssertEqual(pixels(of: EditorFlatten.flatten(captured, annotations: [line])), pixels(of: rough))
    }

    func testFlatteningARoughLineTwiceGivesIdenticalImages() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let line = roughLine(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let first = EditorFlatten.flatten(captured, annotations: [line])
        let second = EditorFlatten.flatten(captured, annotations: [line])

        XCTAssertEqual(pixels(of: first), pixels(of: second))
    }

    func testACrispLineExportsAsTheIdealStraightSegment() {
        // The crisp drawing stays alive behind the rough-or-crisp input: a horizontal 4 px Line
        // paints exactly its own band and nothing above or below it.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let line = roughLine(from: CGPoint(x: 20, y: 60), to: CGPoint(x: 220, y: 60))

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let crisp = pixels(of: EditorFlatten.flatten(captured, annotations: [line], rendering: .crisp))

        func painted(x: Int, y: Int) -> Bool {
            let offset = (y * 240 + x) * 4
            return crisp[offset..<offset + 4] != plain[offset..<offset + 4]
        }
        for x in 20..<220 {
            XCTAssertTrue(painted(x: x, y: 59))
            XCTAssertTrue(painted(x: x, y: 60))
            XCTAssertFalse(painted(x: x, y: 56))
            XCTAssertFalse(painted(x: x, y: 63))
        }
    }

    func testARoughLineExportStaysWithinItsAmplitudeOfTheIdealSegment() {
        // Roughness is paint near the ideal geometry: on a retina capture the wobble is at most
        // 4 px × (bow 1.5 + jitter 1) = 10 px sideways, plus half the 4 px stroke.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let line = roughLine(from: CGPoint(x: 20, y: 60), to: CGPoint(x: 220, y: 60))

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let rough = pixels(of: EditorFlatten.flatten(captured, annotations: [line]))

        var painted = 0
        for y in 0..<120 {
            for x in 0..<240 {
                let offset = (y * 240 + x) * 4
                guard rough[offset..<offset + 4] != plain[offset..<offset + 4] else { continue }
                painted += 1
                XCTAssertTrue((47...73).contains(y), "stray paint at (\(x), \(y))")
                XCTAssertTrue((17...223).contains(x), "stray paint at (\(x), \(y))")
            }
        }
        XCTAssertGreaterThan(painted, 800) // at least the ideal segment's worth of ink landed
    }

    func testARoughLineWobblesDifferentlyOnARetinaCapture() {
        // Same Line, same identity: the export of a display-scale-2 capture differs from the
        // display-scale-1 one because the amplitude is 2 image pixels × the display scale.
        let line = roughLine(from: CGPoint(x: 20, y: 60), to: CGPoint(x: 220, y: 60))

        let atOne = EditorFlatten.flatten(makeCapturedImage(width: 240, height: 120, scale: 1),
                                          annotations: [line])
        let atTwo = EditorFlatten.flatten(makeCapturedImage(width: 240, height: 120, scale: 2),
                                          annotations: [line])

        XCTAssertNotEqual(pixels(of: atOne), pixels(of: atTwo))
    }

    func testARoughArrowExportDiffersFromTheCrispExport() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let arrow = roughArrow(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let rough = EditorFlatten.flatten(captured, annotations: [arrow], rendering: .rough)
        let crisp = EditorFlatten.flatten(captured, annotations: [arrow], rendering: .crisp)

        XCTAssertNotEqual(pixels(of: rough), pixels(of: crisp))
        // Hand-Drawn Style is what export produces unless told otherwise.
        XCTAssertEqual(pixels(of: EditorFlatten.flatten(captured, annotations: [arrow])), pixels(of: rough))
    }

    func testARoughArrowheadExportDiffersFromTheCrispArrowhead() {
        // Not only the shaft: in a band above the shaft that only a wing of the "V" head crosses,
        // the rough export differs from the crisp one.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        var arrow = roughArrow(from: CGPoint(x: 20, y: 60), to: CGPoint(x: 200, y: 60))
        arrow.style.strokeWidth = 8
        let band = CGRect(x: 160, y: 30, width: 40, height: 14) // shaft spans y 56...64, wobble included

        let plain = EditorFlatten.flatten(captured).cropping(to: band)!
        let rough = EditorFlatten.flatten(captured, annotations: [arrow], rendering: .rough).cropping(to: band)!
        let crisp = EditorFlatten.flatten(captured, annotations: [arrow], rendering: .crisp).cropping(to: band)!

        XCTAssertNotEqual(pixels(of: crisp), pixels(of: plain)) // a wing is there
        XCTAssertNotEqual(pixels(of: rough), pixels(of: plain))
        XCTAssertNotEqual(pixels(of: rough), pixels(of: crisp))
    }

    func testFlatteningARoughArrowTwiceGivesIdenticalImages() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let arrow = roughArrow(from: CGPoint(x: 20, y: 30), to: CGPoint(x: 220, y: 90))

        let first = EditorFlatten.flatten(captured, annotations: [arrow])
        let second = EditorFlatten.flatten(captured, annotations: [arrow])

        XCTAssertEqual(pixels(of: first), pixels(of: second))
    }

    func testACrispArrowExportsItsIdealShaftAndHead() {
        // The crisp drawing stays alive behind the rough-or-crisp input: a horizontal 4 px Arrow
        // paints exactly its shaft's band, plus the "V" head behind the tip.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let arrow = roughArrow(from: CGPoint(x: 20, y: 60), to: CGPoint(x: 220, y: 60))

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let crisp = pixels(of: EditorFlatten.flatten(captured, annotations: [arrow], rendering: .crisp))

        func painted(x: Int, y: Int) -> Bool {
            let offset = (y * 240 + x) * 4
            return crisp[offset..<offset + 4] != plain[offset..<offset + 4]
        }
        for x in 20..<200 { // the shaft, clear of the head (14 px long at stroke width 4)
            XCTAssertTrue(painted(x: x, y: 59))
            XCTAssertTrue(painted(x: x, y: 60))
            XCTAssertFalse(painted(x: x, y: 56))
            XCTAssertFalse(painted(x: x, y: 63))
        }
        // The wing ends sit at (206, 52) and (206, 68).
        XCTAssertTrue(painted(x: 206, y: 52))
        XCTAssertTrue(painted(x: 206, y: 67))
        XCTAssertFalse(painted(x: 196, y: 52))
    }

    func testARoughArrowDoesNotDisturbARedactionAwayFromIt() {
        // The redacted region is byte-identical with and without a rough Arrow elsewhere in the image.
        let captured = makeStripedCapturedImage(width: 128, height: 64, scale: 1)
        let hidden = redaction(CGRect(x: 0, y: 0, width: 32, height: 32))
        let arrow = roughArrow(from: CGPoint(x: 60, y: 50), to: CGPoint(x: 120, y: 50))

        let alone = EditorFlatten.flatten(captured, annotations: [hidden])
        let together = EditorFlatten.flatten(captured, annotations: [hidden, arrow])

        let region = CGRect(x: 0, y: 0, width: 32, height: 32)
        XCTAssertEqual(pixels(of: alone.cropping(to: region)!), pixels(of: together.cropping(to: region)!))
        XCTAssertNotEqual(pixels(of: alone), pixels(of: together)) // the Arrow did land
    }

    // MARK: Rough Rectangle (#89)

    func testARoughRectangleExportDiffersFromTheCrispExportWithAndWithoutFill() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let outlined = roughRectangle(CGRect(x: 20, y: 30, width: 200, height: 60))
        let filled = roughRectangle(CGRect(x: 20, y: 30, width: 200, height: 60), fill: green)

        for rectangle in [outlined, filled] {
            let rough = EditorFlatten.flatten(captured, annotations: [rectangle], rendering: .rough)
            let crisp = EditorFlatten.flatten(captured, annotations: [rectangle], rendering: .crisp)

            XCTAssertNotEqual(pixels(of: rough), pixels(of: crisp))
            // Hand-Drawn Style is what export produces unless told otherwise.
            XCTAssertEqual(pixels(of: EditorFlatten.flatten(captured, annotations: [rectangle])),
                           pixels(of: rough))
        }
    }

    func testFlatteningARoughRectangleTwiceGivesIdenticalImages() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rectangle = roughRectangle(CGRect(x: 20, y: 30, width: 200, height: 60), fill: green)

        let first = EditorFlatten.flatten(captured, annotations: [rectangle])
        let second = EditorFlatten.flatten(captured, annotations: [rectangle])

        XCTAssertEqual(pixels(of: first), pixels(of: second))
    }

    func testARoughRectangleIsFilledOnlyWhenRectangleFillIsOn() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)

        let plain = EditorFlatten.flatten(captured)
        let outlined = EditorFlatten.flatten(captured, annotations: [roughRectangle(rect)])
        let filled = EditorFlatten.flatten(captured, annotations: [roughRectangle(rect, fill: green)])

        // Fill on: the whole interior, clear of the wobbling strokes, is the fill colour.
        for (x, y) in [(120, 60), (40, 44), (200, 44), (40, 76), (200, 76)] {
            assertPixel(pixel(of: filled, x: x, y: y), isApproximately: [0, 255, 0, 255])
            // Fill off: the capture shows through untouched.
            XCTAssertEqual(pixel(of: outlined, x: x, y: y), pixel(of: plain, x: x, y: y))
        }
    }

    func testARoughRectanglesFillFollowsItsRoughOutlineNotTheIdealBox() {
        // The fill is the closed outline of the first pass, so it differs from the ideal box the
        // crisp fill paints — compared with a hair-thin, fully transparent stroke so only the fill
        // is on the bitmap.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        var rectangle = roughRectangle(CGRect(x: 20, y: 30, width: 200, height: 60), fill: green)
        rectangle.style.strokeColor = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let rough = pixels(of: EditorFlatten.flatten(captured, annotations: [rectangle], rendering: .rough))
        let crisp = pixels(of: EditorFlatten.flatten(captured, annotations: [rectangle], rendering: .crisp))

        XCTAssertNotEqual(rough, crisp)
        // …while staying a fill of roughly the same box: the two cover about the same area.
        func painted(_ image: [UInt8]) -> Int {
            stride(from: 0, to: image.count, by: 4).filter { image[$0..<$0 + 4] != plain[$0..<$0 + 4] }.count
        }
        XCTAssertEqual(Double(painted(rough)), Double(painted(crisp)), accuracy: Double(painted(crisp)) * 0.1)
    }

    func testARoughRectanglesFillNeverPokesOutOfItsStrokes() {
        // "No slivers of fill poke out of the stroke": over many identities, every stroke width
        // and both display scales, no fill pixel that the strokes leave bare lies on the outer
        // side of a first-pass edge — in particular not in the corner between two overshooting
        // edge ends, which an Ultra-thin stroke is far too narrow to cover.
        let rect = CGRect(x: 40, y: 30, width: 120, height: 60)
        let interior = rect.insetBy(dx: 14, dy: 14)
        let width = 200, height = 120
        var failures: [String] = []
        var bare = 0

        for scale: CGFloat in [1, 2] {
            let captured = makeCapturedImage(width: width, height: height, scale: scale)
            let plain = pixels(of: EditorFlatten.flatten(captured))
            for index in 0..<24 {
                let id = Annotation.ID(UUID(uuidString: String(format: "%08X-0405-4607-8809-0A0B0C0D0E0F",
                                                               index * 7919 + 1))!)
                var outlined = Annotation(id: id, shape: .rectangle(rect), style: .default)
                guard let strokes = RoughStroke.geometry(for: outlined, displayScale: scale,
                                                         rendering: .rough)?.strokes,
                      strokes.count == 8 else { return XCTFail("a Rectangle has eight strokes") }
                let edges = firstPassEdges(Array(strokes.prefix(4)), around: rect)
                for strokeWidth: CGFloat in [1, 2, 4, 8, 12] {
                    outlined.style.strokeWidth = strokeWidth
                    var fillOnly = outlined
                    fillOnly.style.fillColor = green
                    fillOnly.style.strokeColor = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)

                    let fill = pixels(of: EditorFlatten.flatten(captured, annotations: [fillOnly]))
                    let stroke = pixels(of: EditorFlatten.flatten(captured, annotations: [outlined]))

                    var slivers = 0
                    for y in 0..<height {
                        for x in 0..<width {
                            let offset = (y * width + x) * 4
                            guard differs(fill, plain, at: offset), !differs(stroke, plain, at: offset)
                            else { continue }
                            let centre = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                            // Bare fill is fine inside the outline (that is the fill, and no edge
                            // wanders 14 px inwards); count the pixels more than 1.5 px outside
                            // an edge.
                            guard !interior.contains(centre) else { continue }
                            if edges.contains(where: { $0.distanceOutside(centre) > 1.5 }) {
                                slivers += 1
                            } else {
                                bare += 1
                            }
                        }
                    }
                    if slivers > 0 {
                        failures.append("\(id.raw) scale \(scale) width \(strokeWidth): \(slivers) px")
                    }
                }
            }
        }

        XCTAssertTrue(failures.isEmpty,
                      "fill pokes out of the strokes in \(failures.count) of 240 cases: \(failures)")
        XCTAssertGreaterThan(bare, 0) // the check did look at bare fill near the edges
    }

    func testARoughRectangleExportStaysWithinItsAmplitudeOfTheIdealBox() {
        // Roughness is paint near the ideal geometry: on a retina capture an edge wobbles at most
        // 4 px × (bow 1.5 + jitter 1) = 10 px sideways and overshoots a corner by at most
        // 4 px × (1.2 + jitter 1) = 8.8 px, plus half the 4 px stroke.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rectangle = roughRectangle(CGRect(x: 40, y: 30, width: 160, height: 60))

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let rough = pixels(of: EditorFlatten.flatten(captured, annotations: [rectangle]))

        var painted = 0
        for y in 0..<120 {
            for x in 0..<240 {
                let offset = (y * 240 + x) * 4
                guard rough[offset..<offset + 4] != plain[offset..<offset + 4] else { continue }
                painted += 1
                XCTAssertTrue((27...213).contains(x) && (17...103).contains(y), "stray paint at (\(x), \(y))")
                // The interior stays clear: no fill, and no edge wanders 13 px inwards.
                XCTAssertFalse((54...186).contains(x) && (44...76).contains(y), "paint inside at (\(x), \(y))")
            }
        }
        XCTAssertGreaterThan(painted, 1_700) // at least the ideal outline's worth of ink landed
    }

    func testACrispRectangleExportsExactlyAsItDidBeforeHandDrawnStyle() {
        // The crisp drawing stays alive behind the rough-or-crisp input: byte-identical to the
        // Rectangle export that predates Hand-Drawn Style (a plain rect fill, then a plain
        // miter-joined rect stroke), with and without fill, at every stroke width, on whole and
        // fractional pixels, opaque and translucent, down to a degenerate and a zero-size rect.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rects = [CGRect(x: 20, y: 30, width: 200, height: 60),
                     CGRect(x: 20.3, y: 30.7, width: 180.4, height: 50.2),
                     CGRect(x: 50, y: 40, width: 3, height: 2),
                     CGRect(x: 50, y: 40, width: 40, height: 0),
                     CGRect(x: 50, y: 40, width: 0, height: 0)]
        let translucentRed = RGBAColor(red: 1, green: 0, blue: 0, alpha: 0.5)
        let translucentGreen = RGBAColor(red: 0, green: 1, blue: 0, alpha: 0.5)

        for rect in rects {
            for strokeWidth: CGFloat in [1, 2, 4, 8, 12] {
                for (stroke, fill) in [(Annotation.Style.default.strokeColor, nil), (translucentRed, nil),
                                       (Annotation.Style.default.strokeColor, green),
                                       (translucentRed, translucentGreen)] as [(RGBAColor, RGBAColor?)] {
                    var rectangle = roughRectangle(rect, fill: fill)
                    rectangle.style.strokeColor = stroke
                    rectangle.style.strokeWidth = strokeWidth

                    let crisp = EditorFlatten.flatten(captured, annotations: [rectangle], rendering: .crisp)
                    let legacy = legacyRectangleExport(captured, rect: rect, style: rectangle.style)

                    XCTAssertEqual(pixels(of: crisp), pixels(of: legacy),
                                   "\(rect), stroke width \(strokeWidth), fill \(String(describing: fill))")
                }
            }
        }
    }

    func testACrispRectangleKeepsSquareCornersAfterARoundJoinedArrow() {
        // The Arrow's round caps and joins never leak into a Rectangle drawn after it.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rect = CGRect(x: 40, y: 30, width: 100, height: 50)
        var rectangle = roughRectangle(rect)
        rectangle.style.strokeWidth = 12
        let arrow = roughArrow(from: CGPoint(x: 180, y: 20), to: CGPoint(x: 220, y: 100))
        let withArrow = CapturedImage(
            cgImage: EditorFlatten.flatten(captured, annotations: [arrow], rendering: .crisp),
            metrics: captured.metrics)

        let together = EditorFlatten.flatten(captured, annotations: [arrow, rectangle], rendering: .crisp)
        let legacy = legacyRectangleExport(withArrow, rect: rect, style: rectangle.style)

        XCTAssertEqual(pixels(of: together), pixels(of: legacy))
        // The outer corner of a 12 px miter join is painted; a round join would leave it bare.
        XCTAssertNotEqual(pixel(of: together, x: 34, y: 24), pixel(of: captured.cgImage, x: 34, y: 24))
    }

    func testARoughRectangleDoesNotDisturbARedactionAwayFromIt() {
        // The redacted region is byte-identical with and without a rough Rectangle elsewhere.
        let captured = makeStripedCapturedImage(width: 128, height: 64, scale: 1)
        let hidden = redaction(CGRect(x: 0, y: 0, width: 32, height: 32))
        let rectangle = roughRectangle(CGRect(x: 60, y: 20, width: 50, height: 30), fill: green)

        let alone = EditorFlatten.flatten(captured, annotations: [hidden])
        let together = EditorFlatten.flatten(captured, annotations: [hidden, rectangle])

        let region = CGRect(x: 0, y: 0, width: 32, height: 32)
        XCTAssertEqual(pixels(of: alone.cropping(to: region)!), pixels(of: together.cropping(to: region)!))
        XCTAssertNotEqual(pixels(of: alone), pixels(of: together)) // the Rectangle did land
    }

    // MARK: Rough Ellipse (#90)

    func testARoughEllipseExportDiffersFromTheCrispExportWithAndWithoutFill() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let outlined = roughEllipse(CGRect(x: 20, y: 30, width: 200, height: 60))
        let filled = roughEllipse(CGRect(x: 20, y: 30, width: 200, height: 60), fill: green)

        for ellipse in [outlined, filled] {
            let rough = EditorFlatten.flatten(captured, annotations: [ellipse], rendering: .rough)
            let crisp = EditorFlatten.flatten(captured, annotations: [ellipse], rendering: .crisp)

            XCTAssertNotEqual(pixels(of: rough), pixels(of: crisp))
            // Hand-Drawn Style is what export produces unless told otherwise.
            XCTAssertEqual(pixels(of: EditorFlatten.flatten(captured, annotations: [ellipse])),
                           pixels(of: rough))
        }
    }

    func testFlatteningARoughEllipseTwiceGivesIdenticalImages() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let ellipse = roughEllipse(CGRect(x: 20, y: 30, width: 200, height: 60), fill: green)

        let first = EditorFlatten.flatten(captured, annotations: [ellipse])
        let second = EditorFlatten.flatten(captured, annotations: [ellipse])

        XCTAssertEqual(pixels(of: first), pixels(of: second))
    }

    func testARoughEllipseIsFilledOnlyWhenItsFillIsOnAndLeavesItsCornersUntouched() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)

        let plain = EditorFlatten.flatten(captured)
        let outlined = EditorFlatten.flatten(captured, annotations: [roughEllipse(rect)])
        let filled = EditorFlatten.flatten(captured, annotations: [roughEllipse(rect, fill: green)])

        // Fill on: the interior, clear of the wobbling strokes, is the fill colour.
        for (x, y) in [(120, 60), (50, 60), (190, 60), (120, 42), (120, 78)] {
            assertPixel(pixel(of: filled, x: x, y: y), isApproximately: [0, 255, 0, 255])
            // Fill off: the capture shows through untouched.
            XCTAssertEqual(pixel(of: outlined, x: x, y: y), pixel(of: plain, x: x, y: y))
        }
        // The bounding-box corners are outside the ellipse: the capture shows through, fill or not.
        for (x, y) in [(22, 32), (218, 32), (22, 88), (218, 88)] {
            XCTAssertEqual(pixel(of: filled, x: x, y: y), pixel(of: plain, x: x, y: y))
            XCTAssertEqual(pixel(of: outlined, x: x, y: y), pixel(of: plain, x: x, y: y))
        }
    }

    func testARoughEllipsesFillFollowsItsRoughOutlineNotTheIdealEllipse() {
        // The fill is the closed curve through the first pass's points, so it differs from the
        // ideal ellipse the crisp fill paints — compared with a fully transparent stroke so only
        // the fill is on the bitmap.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        var ellipse = roughEllipse(CGRect(x: 20, y: 30, width: 200, height: 60), fill: green)
        ellipse.style.strokeColor = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let rough = pixels(of: EditorFlatten.flatten(captured, annotations: [ellipse], rendering: .rough))
        let crisp = pixels(of: EditorFlatten.flatten(captured, annotations: [ellipse], rendering: .crisp))

        XCTAssertNotEqual(rough, crisp)
        // …while staying a fill of roughly the same ellipse: the two cover about the same area.
        func painted(_ image: [UInt8]) -> Int {
            stride(from: 0, to: image.count, by: 4).filter { image[$0..<$0 + 4] != plain[$0..<$0 + 4] }.count
        }
        XCTAssertEqual(Double(painted(rough)), Double(painted(crisp)), accuracy: Double(painted(crisp)) * 0.1)
    }

    func testARoughEllipsesFillStaysUnderItsFirstPassStroke() {
        // The fill outline is the curve the first pass strokes, so the fill never shows outside the
        // strokes: with a transparent stroke (fill only) and with no fill (strokes only), on every
        // row the outermost fill pixel lies at or inside the outermost stroke pixel.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rect = CGRect(x: 20, y: 30, width: 200, height: 60)
        var fillOnly = roughEllipse(rect, fill: green)
        fillOnly.style.strokeColor = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let fill = pixels(of: EditorFlatten.flatten(captured, annotations: [fillOnly]))
        let stroke = pixels(of: EditorFlatten.flatten(captured, annotations: [roughEllipse(rect)]))

        var rows = 0
        for y in 0..<120 {
            func painted(_ image: [UInt8], _ x: Int) -> Bool {
                let offset = (y * 240 + x) * 4
                return image[offset..<offset + 4] != plain[offset..<offset + 4]
            }
            guard let firstFill = (0..<240).first(where: { painted(fill, $0) }),
                  let lastFill = (0..<240).last(where: { painted(fill, $0) }) else { continue }
            rows += 1
            let firstStroke = (0..<240).first { painted(stroke, $0) } ?? 240
            let lastStroke = (0..<240).last { painted(stroke, $0) } ?? -1
            XCTAssertGreaterThanOrEqual(firstFill, firstStroke, "fill pokes out left on row \(y)")
            XCTAssertLessThanOrEqual(lastFill, lastStroke, "fill pokes out right on row \(y)")
        }
        XCTAssertGreaterThan(rows, 50)
    }

    func testARoughEllipseExportStaysWithinItsAmplitudeOfTheIdealEllipse() {
        // Roughness is paint near the ideal geometry: on a retina capture a point is pushed at most
        // 4 px × 0.7 = 2.8 px along its radius, plus half the 4 px stroke and the curve's own slack
        // between its ten points — all the paint lies in a band 9 px either side of the ideal
        // ellipse, and the interior stays clear.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let ellipse = roughEllipse(CGRect(x: 40, y: 25, width: 160, height: 70))

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let rough = pixels(of: EditorFlatten.flatten(captured, annotations: [ellipse]))

        var painted = 0
        for y in 0..<120 {
            for x in 0..<240 {
                let offset = (y * 240 + x) * 4
                guard rough[offset..<offset + 4] != plain[offset..<offset + 4] else { continue }
                painted += 1
                func level(_ grow: Double) -> Double {
                    let nx = (Double(x) + 0.5 - 120) / (80 + grow), ny = (Double(y) + 0.5 - 60) / (35 + grow)
                    return nx * nx + ny * ny
                }
                XCTAssertLessThanOrEqual(level(9), 1, "stray paint at (\(x), \(y))")
                XCTAssertGreaterThanOrEqual(level(-9), 1, "paint inside at (\(x), \(y))")
            }
        }
        XCTAssertGreaterThan(painted, 1_400) // at least the ideal outline's worth of ink landed
    }

    func testAVerySmallRoughEllipseStillExportsAsARing() {
        // A 12 px Ellipse on a retina capture: the wobble shrinks with it, so the export is still a
        // ring — paint all round, a clear centre — not a scribble.
        let captured = makeCapturedImage(width: 60, height: 60, scale: 2)
        var ellipse = roughEllipse(CGRect(x: 24, y: 24, width: 12, height: 12))
        ellipse.style.strokeWidth = 1

        let plain = EditorFlatten.flatten(captured)
        let rough = EditorFlatten.flatten(captured, annotations: [ellipse])

        XCTAssertEqual(pixel(of: rough, x: 30, y: 30), pixel(of: plain, x: 30, y: 30)) // clear centre
        for octant in 0..<8 { // ink in every direction from the centre, 4 to 8 px out
            let angle = Double(octant) * .pi / 4
            let hit = stride(from: 4.0, through: 8.0, by: 0.5).contains { radius in
                let x = Int((30 + radius * cos(angle)).rounded(.down))
                let y = Int((30 + radius * sin(angle)).rounded(.down))
                return pixel(of: rough, x: x, y: y) != pixel(of: plain, x: x, y: y)
            }
            XCTAssertTrue(hit, "no ink towards octant \(octant)")
        }
    }

    func testACrispEllipseExportsExactlyAsItDidBeforeHandDrawnStyle() {
        // The crisp drawing stays alive behind the rough-or-crisp input: byte-identical to the
        // Ellipse export that predates Hand-Drawn Style (CoreGraphics' own ellipse path, filled and
        // then stroked), with and without fill, at every stroke width, on whole and fractional
        // pixels, opaque and translucent, down to a degenerate and a zero-size rect.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rects = [CGRect(x: 20, y: 30, width: 200, height: 60),
                     CGRect(x: 20.3, y: 30.7, width: 180.4, height: 50.2),
                     CGRect(x: 80, y: 10, width: 37.5, height: 99.25),
                     CGRect(x: 50, y: 40, width: 3, height: 2),
                     CGRect(x: 50, y: 40, width: 40, height: 0),
                     CGRect(x: 50, y: 40, width: 0, height: 0)]
        let translucentRed = RGBAColor(red: 1, green: 0, blue: 0, alpha: 0.5)
        let translucentGreen = RGBAColor(red: 0, green: 1, blue: 0, alpha: 0.5)

        for rect in rects {
            for strokeWidth: CGFloat in [1, 2, 4, 8, 12] {
                for (stroke, fill) in [(Annotation.Style.default.strokeColor, nil), (translucentRed, nil),
                                       (Annotation.Style.default.strokeColor, green),
                                       (translucentRed, translucentGreen)] as [(RGBAColor, RGBAColor?)] {
                    var ellipse = roughEllipse(rect, fill: fill)
                    ellipse.style.strokeColor = stroke
                    ellipse.style.strokeWidth = strokeWidth

                    let crisp = EditorFlatten.flatten(captured, annotations: [ellipse], rendering: .crisp)
                    let legacy = legacyEllipseExport(captured, rect: rect, style: ellipse.style)

                    XCTAssertEqual(pixels(of: crisp), pixels(of: legacy),
                                   "\(rect), stroke width \(strokeWidth), fill \(String(describing: fill))")
                }
            }
        }
    }

    func testACrispEllipseIsUnaffectedByARoundJoinedArrowBeforeIt() {
        // The Arrow's round caps and joins never leak into an Ellipse drawn after it.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let rect = CGRect(x: 40, y: 30, width: 100, height: 50)
        var ellipse = roughEllipse(rect, fill: green)
        ellipse.style.strokeWidth = 12
        let arrow = roughArrow(from: CGPoint(x: 180, y: 20), to: CGPoint(x: 220, y: 100))
        let withArrow = CapturedImage(
            cgImage: EditorFlatten.flatten(captured, annotations: [arrow], rendering: .crisp),
            metrics: captured.metrics)

        let together = EditorFlatten.flatten(captured, annotations: [arrow, ellipse], rendering: .crisp)
        let legacy = legacyEllipseExport(withArrow, rect: rect, style: ellipse.style)

        XCTAssertEqual(pixels(of: together), pixels(of: legacy))
    }

    func testACrispArrowExportsExactlyAsItDidBeforeHandDrawnStyle() {
        // Byte-identical to the Arrow export that predates Hand-Drawn Style (shaft and open "V"
        // head stroked as one round-capped, round-joined path), at every stroke width, on whole and
        // fractional pixels, opaque and translucent, down to a zero-length Arrow.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let arrows = [(CGPoint(x: 20, y: 60), CGPoint(x: 220, y: 60)),
                      (CGPoint(x: 20.3, y: 30.7), CGPoint(x: 200.6, y: 90.2)),
                      (CGPoint(x: 200, y: 100), CGPoint(x: 40, y: 15)),
                      (CGPoint(x: 120, y: 20), CGPoint(x: 120, y: 100)),
                      (CGPoint(x: 50, y: 40), CGPoint(x: 53, y: 42)),
                      (CGPoint(x: 50, y: 40), CGPoint(x: 50, y: 40))]
        let translucentRed = RGBAColor(red: 1, green: 0, blue: 0, alpha: 0.5)

        for (start, end) in arrows {
            for strokeWidth: CGFloat in [1, 2, 4, 8, 12] {
                for stroke in [Annotation.Style.default.strokeColor, translucentRed] {
                    var arrow = roughArrow(from: start, to: end)
                    arrow.style.strokeColor = stroke
                    arrow.style.strokeWidth = strokeWidth

                    let crisp = EditorFlatten.flatten(captured, annotations: [arrow], rendering: .crisp)
                    let legacy = legacyArrowExport(captured, from: start, to: end, style: arrow.style)

                    XCTAssertEqual(pixels(of: crisp), pixels(of: legacy),
                                   "\(start) → \(end), stroke width \(strokeWidth), \(stroke)")
                }
            }
        }
    }

    func testARoughEllipseDoesNotDisturbARedactionAwayFromIt() {
        // The redacted region is byte-identical with and without a rough Ellipse elsewhere.
        let captured = makeStripedCapturedImage(width: 128, height: 64, scale: 1)
        let hidden = redaction(CGRect(x: 0, y: 0, width: 32, height: 32))
        let ellipse = roughEllipse(CGRect(x: 60, y: 20, width: 50, height: 30), fill: green)

        let alone = EditorFlatten.flatten(captured, annotations: [hidden])
        let together = EditorFlatten.flatten(captured, annotations: [hidden, ellipse])

        let region = CGRect(x: 0, y: 0, width: 32, height: 32)
        XCTAssertEqual(pixels(of: alone.cropping(to: region)!), pixels(of: together.cropping(to: region)!))
        XCTAssertNotEqual(pixels(of: alone), pixels(of: together)) // the Ellipse did land
    }

    func testRedactionOutputIsUnchangedByTheRoughOrCrispInput() {
        let captured = makeStripedCapturedImage(width: 64, height: 64, scale: 2)
        let hidden = redaction(CGRect(x: 8, y: 8, width: 40, height: 40))

        let rough = EditorFlatten.flatten(captured, annotations: [hidden], rendering: .rough)
        let crisp = EditorFlatten.flatten(captured, annotations: [hidden], rendering: .crisp)

        XCTAssertEqual(pixels(of: rough), pixels(of: crisp))
    }

    func testARedactionExportsExactlyAsItDidBeforeHandDrawnStyle() {
        // "Redaction output is pixel-identical to before": the whole export is byte-identical to
        // the Redaction drawing that predates Hand-Drawn Style, reproduced below with plain
        // CoreGraphics calls and never passing through the rough-stroke generator or the
        // rough-or-crisp input — for both effects, every strength, both display scales, on whole
        // and fractional pixels and straddling the image edge.
        let rects = [CGRect(x: 8, y: 8, width: 40, height: 40),
                     CGRect(x: 10.3, y: 5.6, width: 50.5, height: 30.2),
                     CGRect(x: 100, y: 40, width: 60, height: 60)]

        for scale: CGFloat in [1, 2] {
            let captured = makeStripedCapturedImage(width: 128, height: 64, scale: scale)
            let plain = pixels(of: captured.cgImage)
            for mode in [RedactionEffect.Mode.pixelate, .blur] {
                for strength in [RedactionEffect.Strength.light, .medium, .strong] {
                    for rect in rects {
                        let hidden = redaction(rect, mode: mode, strength: strength)

                        let legacy = pixels(of: legacyRedactionExport(captured, hidden))

                        XCTAssertNotEqual(legacy, plain) // the baseline did redact something
                        for rendering in [RoughStroke.Rendering.rough, .crisp] {
                            let exported = EditorFlatten.flatten(captured, annotations: [hidden],
                                                                 rendering: rendering)
                            XCTAssertEqual(pixels(of: exported), legacy,
                                           "\(mode) \(strength) \(rect) at \(scale)x, \(rendering)")
                        }
                    }
                }
            }
        }
    }

    func testARoughLineDoesNotDisturbARedactionAwayFromIt() {
        // The redacted region is byte-identical with and without a rough Line elsewhere in the image.
        let captured = makeStripedCapturedImage(width: 128, height: 64, scale: 1)
        let hidden = redaction(CGRect(x: 0, y: 0, width: 32, height: 32))
        let line = roughLine(from: CGPoint(x: 60, y: 50), to: CGPoint(x: 120, y: 50))

        let alone = EditorFlatten.flatten(captured, annotations: [hidden])
        let together = EditorFlatten.flatten(captured, annotations: [hidden, line])

        let region = CGRect(x: 0, y: 0, width: 32, height: 32)
        XCTAssertEqual(pixels(of: alone.cropping(to: region)!), pixels(of: together.cropping(to: region)!))
        XCTAssertNotEqual(pixels(of: alone), pixels(of: together)) // the Line did land
    }

    // MARK: Freehand (#78)

    func testARoughFreehandExportDiffersFromTheCrispExport() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let stroke = roughFreehand(freehandScribble)

        let rough = EditorFlatten.flatten(captured, annotations: [stroke], rendering: .rough)
        let crisp = EditorFlatten.flatten(captured, annotations: [stroke], rendering: .crisp)

        XCTAssertNotEqual(pixels(of: rough), pixels(of: crisp))
        XCTAssertNotEqual(pixels(of: crisp), pixels(of: captured.cgImage)) // the crisp stroke landed
        // Hand-Drawn Style is what export produces unless told otherwise.
        XCTAssertEqual(pixels(of: EditorFlatten.flatten(captured, annotations: [stroke])), pixels(of: rough))
    }

    func testFlatteningARoughFreehandStrokeTwiceGivesIdenticalImages() {
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let stroke = roughFreehand(freehandScribble)

        let first = EditorFlatten.flatten(captured, annotations: [stroke])
        let second = EditorFlatten.flatten(captured, annotations: [stroke])

        XCTAssertEqual(pixels(of: first), pixels(of: second))
    }

    func testAFreehandExportPaintsExactlyTheGeneratorsValueAtTheCapturesDisplayScale() {
        // The canvas draws this same Core value (only scaled through its transform), so the export
        // and the canvas agree on a retina capture by construction: here the export is checked
        // against the generator's value painted directly, at both display scales and both inputs.
        for scale: CGFloat in [1, 2] {
            let captured = makeCapturedImage(width: 240, height: 120, scale: scale)
            for rendering in [RoughStroke.Rendering.rough, .crisp] {
                var stroke = roughFreehand(freehandScribble)
                stroke.style.strokeWidth = 6
                let geometry = RoughStroke.geometry(for: stroke, displayScale: scale, rendering: rendering)!

                let exported = EditorFlatten.flatten(captured, annotations: [stroke], rendering: rendering)
                let reference = referenceStrokeExport(captured, geometry, style: stroke.style)

                XCTAssertEqual(pixels(of: exported), pixels(of: reference), "\(scale)x, \(rendering)")
            }
        }
    }

    func testARoughFreehandExportStaysNearItsSmoothedPath() {
        // Roughness is paint near the ideal geometry: on a retina capture every painted pixel is
        // within the wobble (4 px × (bow 1.5 + jitter 1)) plus half the 4 px stroke of the smoothed
        // path, with a pixel of antialiasing slack.
        let captured = makeCapturedImage(width: 240, height: 120, scale: 2)
        let stroke = roughFreehand(freehandScribble)

        let plain = pixels(of: EditorFlatten.flatten(captured))
        let rough = pixels(of: EditorFlatten.flatten(captured, annotations: [stroke]))

        var painted = 0
        for y in 0..<120 {
            for x in 0..<240 {
                let offset = (y * 240 + x) * 4
                guard rough[offset..<offset + 4] != plain[offset..<offset + 4] else { continue }
                painted += 1
                let centre = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                XCTAssertLessThanOrEqual(Freehand.distance(from: centre, toStroke: freehandScribble),
                                         4 * 2.5 + 2 + 1.5, "stray paint at (\(x), \(y))")
            }
        }
        XCTAssertGreaterThan(painted, 600) // at least the stroke's worth of ink landed
    }

    /// A Number Marker's digit is the system face in both styles, so it exports identically.
    func testNumberMarkerExportsIdenticallyUnderTheRoughOrCrispInput() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let badge = numberBadge(at: CGPoint(x: 40, y: 40))

        let rough = EditorFlatten.flatten(captured, annotations: [badge], rendering: .rough)
        let crisp = EditorFlatten.flatten(captured, annotations: [badge], rendering: .crisp)

        XCTAssertEqual(pixels(of: rough), pixels(of: crisp))
    }

    /// Text follows the same input as the strokes (Clean Style switches both together): Playpen Sans
    /// under `.rough`, the system face under `.crisp`, drawn at the same first baseline.
    func testTextExportsInTheFaceTheRoughOrCrispInputSelects() {
        let captured = makeCapturedImage(width: 200, height: 120, scale: 2)
        let label = Annotation(id: Annotation.ID(),
                               shape: .text(CGRect(x: 80, y: 30, width: 100, height: 40), string: "Hi"),
                               style: .default)

        let rough = EditorFlatten.flatten(captured, annotations: [label], rendering: .rough)
        let crisp = EditorFlatten.flatten(captured, annotations: [label], rendering: .crisp)

        XCTAssertNotEqual(pixels(of: rough), pixels(of: crisp))
    }

    // MARK: - Helpers

    /// A Line with a fixed identity, so its roughness — and therefore its pixels — is the same in
    /// every run.
    private func roughLine(from start: CGPoint, to end: CGPoint) -> Annotation {
        Annotation(id: Annotation.ID(UUID(uuidString: "00010203-0405-4607-8809-0A0B0C0D0E0F")!),
                   shape: .line(start: start, end: end), style: .default)
    }

    /// An Arrow with the same fixed identity.
    private func roughArrow(from start: CGPoint, to end: CGPoint) -> Annotation {
        Annotation(id: Annotation.ID(UUID(uuidString: "00010203-0405-4607-8809-0A0B0C0D0E0F")!),
                   shape: .arrow(start: start, end: end), style: .default)
    }

    /// A Freehand stroke with the same fixed identity.
    private func roughFreehand(_ points: [CGPoint]) -> Annotation {
        Annotation(id: Annotation.ID(UUID(uuidString: "00010203-0405-4607-8809-0A0B0C0D0E0F")!),
                   shape: .freehand(points: points), style: .default)
    }

    /// A wandering stroke with uneven spacing across a 240×120 capture, as a drag would sample it.
    private let freehandScribble: [CGPoint] = [
        CGPoint(x: 20, y: 60), CGPoint(x: 34, y: 41), CGPoint(x: 62, y: 30), CGPoint(x: 81, y: 47),
        CGPoint(x: 88, y: 80), CGPoint(x: 120, y: 96), CGPoint(x: 170, y: 84), CGPoint(x: 211, y: 42),
    ]

    /// A generator value painted onto the capture with plain CoreGraphics calls: flipped into image
    /// space, every stroke subpath stroked separately with round caps and joins.
    private func referenceStrokeExport(_ captured: CapturedImage, _ geometry: RoughStroke.Geometry,
                                       style: Annotation.Style) -> CGImage {
        let image = captured.cgImage
        let context = CGContext(
            data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        context.translateBy(x: 0, y: CGFloat(image.height))
        context.scaleBy(x: 1, y: -1)
        context.setStrokeColor(style.strokeColor.cgColor)
        context.setLineWidth(style.strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for subpath in geometry.strokes {
            context.beginPath()
            for segment in subpath {
                switch segment {
                case .move(let to): context.move(to: to)
                case .line(let to): context.addLine(to: to)
                case .cubic(let control1, let control2, let to):
                    context.addCurve(to: to, control1: control1, control2: control2)
                case .close: context.closePath()
                }
            }
            context.strokePath()
        }
        return context.makeImage()!
    }

    private let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)

    /// A Rectangle with the same fixed identity, optionally with a Rectangle Fill.
    private func roughRectangle(_ rect: CGRect, fill: RGBAColor? = nil) -> Annotation {
        var style = Annotation.Style.default
        style.fillColor = fill
        return Annotation(id: Annotation.ID(UUID(uuidString: "00010203-0405-4607-8809-0A0B0C0D0E0F")!),
                          shape: .rectangle(rect), style: style)
    }

    /// One first-pass Rectangle edge stroke, sampled along its side: for a point within the
    /// stroke's own span along that side, how far it lies on the outer side of the stroke.
    private struct SampledEdge {
        /// The side's start corner, its direction, and its outward normal (image space is y-down
        /// and the corners run clockwise on screen).
        let corner: CGPoint, along: CGPoint, outward: CGPoint
        /// (position along the side, offset outwards) of the stroke's centre line, in order.
        let samples: [(along: CGFloat, outward: CGFloat)]

        /// How far `point` lies outside the stroke's centre line; negative inside it, and
        /// `-infinity` beyond the stroke's ends (where this stroke says nothing).
        func distanceOutside(_ point: CGPoint) -> CGFloat {
            let dx = point.x - corner.x, dy = point.y - corner.y
            let a = dx * along.x + dy * along.y, o = dx * outward.x + dy * outward.y
            guard let first = samples.first, let last = samples.last,
                  first.along <= a, a <= last.along else { return -.infinity }
            // The stroke only ever advances along its side, so bisect for the samples either side.
            var low = 0, high = samples.count - 1
            while high - low > 1 {
                let middle = (low + high) / 2
                if samples[middle].along <= a { low = middle } else { high = middle }
            }
            let before = samples[low], after = samples[high]
            guard after.along > before.along else { return o - before.outward }
            let t = (a - before.along) / (after.along - before.along)
            return o - (before.outward + (after.outward - before.outward) * t)
        }
    }

    /// The four first-pass edge strokes of a rough Rectangle (each a move and one cubic), sampled
    /// against the sides of `rect` in the generator's order: top, right, bottom, left.
    private func firstPassEdges(_ strokes: [RoughStroke.Subpath], around rect: CGRect) -> [SampledEdge] {
        let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
        return strokes.enumerated().compactMap { index, stroke in
            guard stroke.count == 2, case .move(let p0) = stroke[0],
                  case .cubic(let p1, let p2, let p3) = stroke[1] else { return nil }
            let a = corners[index], b = corners[(index + 1) % 4]
            let length = hypot(b.x - a.x, b.y - a.y)
            let along = CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length)
            let outward = CGPoint(x: along.y, y: -along.x)
            let samples = (0...400).map { step -> (along: CGFloat, outward: CGFloat) in
                let t = CGFloat(step) / 400, m = 1 - t
                let w0 = m * m * m, w1 = 3 * m * m * t, w2 = 3 * m * t * t, w3 = t * t * t
                let dx = w0 * p0.x + w1 * p1.x + w2 * p2.x + w3 * p3.x - a.x
                let dy = w0 * p0.y + w1 * p1.y + w2 * p2.y + w3 * p3.y - a.y
                return (dx * along.x + dy * along.y, dx * outward.x + dy * outward.y)
            }
            return SampledEdge(corner: a, along: along, outward: outward, samples: samples)
        }
    }

    /// An Ellipse with the same fixed identity, optionally with a fill.
    private func roughEllipse(_ rect: CGRect, fill: RGBAColor? = nil) -> Annotation {
        var style = Annotation.Style.default
        style.fillColor = fill
        return Annotation(id: Annotation.ID(UUID(uuidString: "00010203-0405-4607-8809-0A0B0C0D0E0F")!),
                          shape: .ellipse(rect), style: style)
    }

    /// A bitmap of the capture with a y-down image-space transform and the style's stroke colour and
    /// width set — the state the export drew its shapes in before Hand-Drawn Style.
    private func legacyContext(_ captured: CapturedImage, style: Annotation.Style) -> CGContext {
        let image = captured.cgImage
        let context = CGContext(
            data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        context.translateBy(x: 0, y: CGFloat(image.height))
        context.scaleBy(x: 1, y: -1)
        context.setStrokeColor(style.strokeColor.cgColor)
        context.setLineWidth(style.strokeWidth)
        return context
    }

    /// The Ellipse export as it was drawn before Hand-Drawn Style, reproduced with plain
    /// CoreGraphics calls: `addEllipse(in:)` filled when the style has a fill, then `addEllipse(in:)`
    /// stroked in the context's default butt-cap, miter-join state.
    private func legacyEllipseExport(_ captured: CapturedImage, rect: CGRect,
                                     style: Annotation.Style) -> CGImage {
        let context = legacyContext(captured, style: style)
        if let fill = style.fillColor {
            context.setFillColor(fill.cgColor)
            context.addEllipse(in: rect)
            context.fillPath()
        }
        context.addEllipse(in: rect)
        context.strokePath()
        return context.makeImage()!
    }

    /// The Arrow export as it was drawn before Hand-Drawn Style, reproduced with plain CoreGraphics
    /// calls: the shaft and the open "V" head (from the shared arrowhead geometry) stroked as one
    /// path with round caps and round joins.
    private func legacyArrowExport(_ captured: CapturedImage, from start: CGPoint, to end: CGPoint,
                                   style: Annotation.Style) -> CGImage {
        let context = legacyContext(captured, style: style)
        let head = AnnotationGeometry.arrowheadMetrics(strokeWidth: style.strokeWidth)
        let (left, right) = AnnotationGeometry.arrowheadWings(from: start, to: end,
                                                             length: head.length, width: head.width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.beginPath()
        context.move(to: start); context.addLine(to: end)
        context.move(to: left); context.addLine(to: end); context.addLine(to: right)
        context.strokePath()
        return context.makeImage()!
    }

    /// The Redaction export as it was drawn before Hand-Drawn Style, reproduced with plain
    /// CoreGraphics calls: the effect's full-screenshot render of the original capture, cropped to
    /// the redaction and drawn upright (mirrored around its rect) with no interpolation.
    private func legacyRedactionExport(_ captured: CapturedImage, _ annotation: Annotation) -> CGImage {
        let context = legacyContext(captured, style: annotation.style)
        let rendered = RedactionEffect.Source(image: captured.cgImage)?
            .rendered(for: annotation.style.redactionVariant, displayScale: captured.metrics.scale)
        if case .redaction(let rect) = annotation.shape, let (drawRect, patch) = rendered?.patch(for: rect) {
            context.saveGState()
            context.interpolationQuality = .none
            context.translateBy(x: 0, y: drawRect.minY + drawRect.maxY)
            context.scaleBy(x: 1, y: -1)
            context.draw(patch, in: drawRect)
            context.restoreGState()
        }
        return context.makeImage()!
    }

    /// The Rectangle export as it was drawn before Hand-Drawn Style, reproduced with plain
    /// CoreGraphics calls: the capture, then (in y-down image space) `fill(rect)` when the style has
    /// a fill and `stroke(rect)` in the context's default butt-cap, miter-join state.
    private func legacyRectangleExport(_ captured: CapturedImage, rect: CGRect,
                                       style: Annotation.Style) -> CGImage {
        let image = captured.cgImage
        let context = CGContext(
            data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        context.translateBy(x: 0, y: CGFloat(image.height))
        context.scaleBy(x: 1, y: -1)
        context.setStrokeColor(style.strokeColor.cgColor)
        context.setLineWidth(style.strokeWidth)
        if let fill = style.fillColor {
            context.setFillColor(fill.cgColor)
            context.fill(rect)
        }
        context.stroke(rect)
        return context.makeImage()!
    }

    private func redaction(_ rect: CGRect,
                           mode: RedactionEffect.Mode = .pixelate,
                           strength: RedactionEffect.Strength = .strong) -> Annotation {
        var style = Annotation.Style.default
        style.redactionMode = mode
        style.redactionStrength = strength
        return Annotation(id: Annotation.ID(), shape: .redaction(rect), style: style)
    }

    /// A medium Number Marker badge in the orange-red default style at `center`.
    private func numberBadge(at center: CGPoint) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .number(center: center), style: .numberDefault)
    }

    /// The RGBA bytes of a square region around an image point — used to compare two badges' looks.
    private func badgeRegion(of image: CGImage, around center: CGPoint, half: Int = 16) -> [UInt8] {
        let all = pixels(of: image)
        var region: [UInt8] = []
        for y in (Int(center.y) - half)...(Int(center.y) + half) {
            for x in (Int(center.x) - half)...(Int(center.x) + half) {
                let offset = (y * image.width + x) * 4
                region.append(contentsOf: all[offset..<offset + 4])
            }
        }
        return region
    }

    /// Asserts the exported image is byte-identical to an effect patch over the patch's rect.
    private func assertRegion(of exported: CGImage, matches patch: (rect: CGRect, image: CGImage),
                              file: StaticString = #filePath, line: UInt = #line) {
        let exportedPixels = pixels(of: exported)
        let patchPixels = pixels(of: patch.image)
        for y in 0..<Int(patch.rect.height) {
            for x in 0..<Int(patch.rect.width) {
                let exportedOffset = ((y + Int(patch.rect.minY)) * exported.width
                                      + x + Int(patch.rect.minX)) * 4
                let patchOffset = (y * patch.image.width + x) * 4
                XCTAssertEqual(Array(exportedPixels[exportedOffset..<exportedOffset + 4]),
                               Array(patchPixels[patchOffset..<patchOffset + 4]),
                               "redacted pixel (\(x), \(y)) differs between export and RedactionEffect",
                               file: file, line: line)
            }
        }
    }

    /// Whether the RGBA pixel starting at byte `offset` differs between two pixel buffers.
    private func differs(_ a: [UInt8], _ b: [UInt8], at offset: Int) -> Bool {
        a[offset] != b[offset] || a[offset + 1] != b[offset + 1]
            || a[offset + 2] != b[offset + 2] || a[offset + 3] != b[offset + 3]
    }

    /// The count of bytes where two equally-sized pixel buffers disagree.
    private func differingBytes(_ a: [UInt8], from b: [UInt8]) -> Int {
        zip(a, b).filter { $0 != $1 }.count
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
