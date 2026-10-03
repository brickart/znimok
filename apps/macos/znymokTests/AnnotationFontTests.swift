import XCTest
import CoreText

/// Unit tests for `AnnotationFont`: the bundled Playpen Sans resolves, covers the app's own Cyrillic
/// name, and carries emphasis on the `wght` axis rather than faux-bold (CONTEXT.md "Playpen Sans").
final class AnnotationFontTests: XCTestCase {

    func testBundledPlaypenSansLoads() throws {
        XCTAssertNotNil(AnnotationFont.playpenSans, "PlaypenSans[wght].ttf missing from the bundle")
        let font = AnnotationFont.text(size: 32)
        XCTAssertEqual(CTFontCopyFamilyName(font) as String, "Playpen Sans")
        XCTAssertEqual(CTFontGetSize(font), 32)
    }

    func testCoversUkrainianCyrillic() {
        let font = AnnotationFont.text(size: 32)
        // The app's own name plus the Ukrainian-specific letters.
        let characters = Array("знімокЗНІМОКіїєґІЇЄҐ".utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        let allMapped = CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
        XCTAssertTrue(allMapped)
        XCTAssertFalse(glyphs.contains(0))
    }

    func testEmphasisComesFromTheWeightAxis() throws {
        let font = AnnotationFont.text(size: 32)
        let variation = try XCTUnwrap(CTFontCopyVariation(font) as? [Int: CGFloat])
        XCTAssertEqual(variation[AnnotationFont.weightAxis], AnnotationFont.textWeight)
        // The axis really changes the outlines: wider strokes than the font's default (400) instance.
        let regular = CTFontCreateWithFontDescriptor(try XCTUnwrap(AnnotationFont.playpenSans), 32, nil)
        XCTAssertNotEqual(advance(of: "m", in: font), advance(of: "m", in: regular))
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
