import XCTest
import CoreText

/// Unit tests for `AnnotationFont`: the bundled Playpen Sans resolves, covers the app's own Cyrillic
/// name, and carries emphasis on the `wght` axis rather than faux-bold (CONTEXT.md "Playpen Sans").
final class AnnotationFontTests: XCTestCase {

    func testBundledPlaypenSansLoads() throws {
        XCTAssertNotNil(AnnotationFont.playpenSans, "PlaypenSans[wght].ttf missing from the bundle")
        let font = AnnotationFont.text(size: 32, rendering: .rough)
        XCTAssertEqual(CTFontCopyFamilyName(font) as String, "Playpen Sans")
        XCTAssertEqual(CTFontGetSize(font), 32)
    }

    func testCoversUkrainianCyrillic() {
        let font = AnnotationFont.text(size: 32, rendering: .rough)
        // The app's own name plus the Ukrainian-specific letters.
        let characters = Array("знімокЗНІМОКіїєґІЇЄҐ".utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        let allMapped = CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
        XCTAssertTrue(allMapped)
        XCTAssertFalse(glyphs.contains(0))
    }

    func testEmphasisComesFromTheWeightAxis() throws {
        let font = AnnotationFont.text(size: 32, rendering: .rough)
        let variation = try XCTUnwrap(CTFontCopyVariation(font) as? [Int: CGFloat])
        XCTAssertEqual(variation[AnnotationFont.weightAxis], AnnotationFont.textWeight)
        // The axis really changes the outlines: wider strokes than the font's default (400) instance.
        let regular = CTFontCreateWithFontDescriptor(try XCTUnwrap(AnnotationFont.playpenSans), 32, nil)
        XCTAssertNotEqual(advance(of: "m", in: font), advance(of: "m", in: regular))
    }

    /// `calt` is on by default, so repeated letters pick differing alternates — and contextually, so a
    /// second layout of the same string picks the very same glyphs.
    func testContextualAlternatesVaryRepeatsAndAreStable() {
        let font = AnnotationFont.text(size: 32, rendering: .rough)
        for string in ["aaaa", "оооо"] {
            let first = glyphs(laying: string, in: font)
            XCTAssertEqual(first.count, 4)
            XCTAssertGreaterThan(Set(first).count, 1, "\(string) laid out as identical glyphs \(first)")
            XCTAssertEqual(glyphs(laying: string, in: font), first, "\(string) re-rolled between layouts")
        }
    }

    func testNumberMarkerDigitsUseTheSemiboldSystemFace() throws {
        let font = AnnotationFont.numberMarker(size: 20)
        XCTAssertEqual(CTFontGetSize(font), 20)
        XCTAssertNotEqual(CTFontCopyFamilyName(font) as String, "Playpen Sans")
        let system = CTFontCreateUIFontForLanguage(.system, 20, nil)
        XCTAssertEqual(CTFontCopyFamilyName(font) as String,
                       system.map { CTFontCopyFamilyName($0) as String })
        let traits = try XCTUnwrap(CTFontCopyTraits(font) as? [CFString: Any])
        let weight = try XCTUnwrap(traits[kCTFontWeightTrait] as? CGFloat)
        XCTAssertEqual(weight, 0.3, accuracy: 0.05) // semibold
    }

    func testFirstBaselineSitsOneAscentBelowTheBoxTop() {
        let box = CGRect(x: 12, y: 30, width: 100, height: 40)
        for rendering: RoughStroke.Rendering in [.rough, .crisp] {
            let baseline = AnnotationFont.firstBaseline(in: box, fontSize: 32, rendering: rendering)
            XCTAssertEqual(baseline.x, 12)
            XCTAssertEqual(baseline.y, 30 + CTFontGetAscent(AnnotationFont.text(size: 32, rendering: rendering)),
                           accuracy: 0.001)
        }
        // The two faces' ascents differ, so the baseline really follows the chosen face.
        XCTAssertNotEqual(AnnotationFont.firstBaseline(in: box, fontSize: 32, rendering: .rough).y,
                          AnnotationFont.firstBaseline(in: box, fontSize: 32, rendering: .crisp).y)
    }

    // MARK: - Clean Style

    /// Clean Style restores the text annotations' pre-Playpen look: the semibold system UI face.
    func testCleanStyleTextUsesTheSemiboldSystemFace() throws {
        let font = AnnotationFont.text(size: 32, rendering: .crisp)
        XCTAssertEqual(CTFontGetSize(font), 32)
        XCTAssertNotEqual(CTFontCopyFamilyName(font) as String, "Playpen Sans")
        let system = CTFontCreateUIFontForLanguage(.system, 32, nil)
        XCTAssertEqual(CTFontCopyFamilyName(font) as String,
                       system.map { CTFontCopyFamilyName($0) as String })
        let traits = try XCTUnwrap(CTFontCopyTraits(font) as? [CFString: Any])
        let weight = try XCTUnwrap(traits[kCTFontWeightTrait] as? CGFloat)
        XCTAssertEqual(weight, 0.3, accuracy: 0.05) // semibold
    }

    /// The canvas draws a label at its on-screen point size and the export at its image-pixel size, so
    /// the Clean Style face must scale linearly — the system font's automatic optical sizing would make
    /// the export several percent narrower than the canvas.
    func testCleanStyleTextScalesLinearlyWithSize() {
        let string = "Hзнімок nnnn"
        let small = AnnotationFont.text(size: 11, rendering: .crisp)
        let large = AnnotationFont.text(size: 44, rendering: .crisp)
        XCTAssertEqual(width(of: string, in: large) / 44, width(of: string, in: small) / 11, accuracy: 0.0001)
        XCTAssertEqual(CTFontGetAscent(large) / 44, CTFontGetAscent(small) / 11, accuracy: 0.0001)
    }

    /// Clean Style changes the text face in the export too, so canvas and export always agree.
    func testFlattenedTextFollowsTheRendering() {
        let captured = makeCapturedImage(width: 400, height: 80)
        let label = Annotation(id: Annotation.ID(),
                               shape: .text(CGRect(x: 4, y: 4, width: 380, height: 60), string: "знімок nnnnnn"),
                               style: .default)

        let handDrawn = EditorFlatten.flatten(captured, annotations: [label], rendering: .rough)
        let clean = EditorFlatten.flatten(captured, annotations: [label], rendering: .crisp)

        XCTAssertNotEqual(pixels(of: handDrawn), pixels(of: clean))
        XCTAssertEqual(pixels(of: clean),
                       pixels(of: EditorFlatten.flatten(captured, annotations: [label], rendering: .crisp)))
    }

    func testFlattenedTextIsStableAcrossRenders() {
        let captured = makeCapturedImage(width: 400, height: 80)
        let label = Annotation(id: Annotation.ID(),
                               shape: .text(CGRect(x: 4, y: 4, width: 380, height: 60), string: "знімок nnnnnn"),
                               style: .default)

        let first = EditorFlatten.flatten(captured, annotations: [label])
        let second = EditorFlatten.flatten(captured, annotations: [label])
        let plain = EditorFlatten.flatten(captured)

        // `calt` is contextual, not random: the same string renders identically every time.
        XCTAssertEqual(pixels(of: first), pixels(of: second))
        XCTAssertNotEqual(pixels(of: first), pixels(of: plain))
    }

    // MARK: - Helpers

    private func makeCapturedImage(width: Int, height: Int) -> CapturedImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(gray: 0.1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return CapturedImage(cgImage: context.makeImage()!,
                             metrics: CapturedImageMetrics(pixelWidth: width, pixelHeight: height, scale: 1))
    }

    /// The glyph IDs Core Text shapes `string` into with the font's default features.
    private func glyphs(laying string: String, in font: CTFont) -> [CGGlyph] {
        let attributes = [kCTFontAttributeName: font] as CFDictionary
        let line = CTLineCreateWithAttributedString(CFAttributedStringCreate(nil, string as CFString, attributes)!)
        return (CTLineGetGlyphRuns(line) as? [CTRun] ?? []).flatMap { run -> [CGGlyph] in
            var glyphs = [CGGlyph](repeating: 0, count: CTRunGetGlyphCount(run))
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            return glyphs
        }
    }

    /// The typographic width of `string` laid out in `font`, tracking and kerning included.
    private func width(of string: String, in font: CTFont) -> CGFloat {
        let attributes = [kCTFontAttributeName: font] as CFDictionary
        let line = CTLineCreateWithAttributedString(CFAttributedStringCreate(nil, string as CFString, attributes)!)
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    private func advance(of string: String, in font: CTFont) -> CGFloat {
        let characters = Array(string.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
        return CGFloat(CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, nil, glyphs.count))
    }

    private func pixels(of image: CGImage) -> Data {
        image.dataProvider?.data as Data? ?? Data()
    }
}
