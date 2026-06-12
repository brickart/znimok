import XCTest
import CoreGraphics

/// Unit tests for `RedactionEffect`: the pure pixelate math behind Manual Redaction (ADR 0008) —
/// strength → cell size in image pixels (density-aware), and the cell-averaged patch sampled from
/// the original screenshot through an image-anchored grid. Canvas preview and export flatten both
/// render through this Core, so its contract is what makes "looks hidden == is hidden" true.
final class RedactionEffectTests: XCTestCase {

    // MARK: - Strength mapping

    func testStrongerStrengthMapsToLargerCells() {
        let light = RedactionEffect.cellSize(for: .light, displayScale: 1)
        let medium = RedactionEffect.cellSize(for: .medium, displayScale: 1)
        let strong = RedactionEffect.cellSize(for: .strong, displayScale: 1)

        XCTAssertLessThan(light, medium)
        XCTAssertLessThan(medium, strong)
    }

    func testCellSizeIsDensityAware() {
        // Strength is defined in image pixels but scales with the capture's backing density, so a
        // strong redaction hides text equally on Retina and non-Retina captures.
        for strength in RedactionEffect.Strength.allCases {
            XCTAssertEqual(RedactionEffect.cellSize(for: strength, displayScale: 2),
                           RedactionEffect.cellSize(for: strength, displayScale: 1) * 2)
        }
    }

    func testDefaultStrengthIsStrongPixelate() {
        XCTAssertEqual(RedactionEffect.defaultStrength, .strong)
    }

    func testStrongerStrengthMapsToLargerBlurRadius() {
        let light = RedactionEffect.blurRadius(for: .light, displayScale: 1)
        let medium = RedactionEffect.blurRadius(for: .medium, displayScale: 1)
        let strong = RedactionEffect.blurRadius(for: .strong, displayScale: 1)

        XCTAssertLessThan(light, medium)
        XCTAssertLessThan(medium, strong)
    }

    func testBlurRadiusIsDensityAware() {
        // Same contract as the pixelate cell: defined in image pixels but scaled by the capture's
        // backing density, so blur hides text equally on Retina and non-Retina captures.
        for strength in RedactionEffect.Strength.allCases {
            XCTAssertEqual(RedactionEffect.blurRadius(for: strength, displayScale: 2),
                           RedactionEffect.blurRadius(for: strength, displayScale: 1) * 2)
        }
    }

    // MARK: - Blur

    func testBlurredUniformContentStaysItsOwnColor() {
        let source = makeSource(width: 16, height: 16) { _, _ in Gray(value: 200) }

        let patch = source.blurred(radius: 4)!.patch(for: CGRect(x: 0, y: 0, width: 16, height: 16))!
        let pixels = rgba(of: patch.image)

        XCTAssertTrue(pixels.enumerated().allSatisfy { index, byte in
            index % 4 == 3 ? byte == 255 : byte == 200
        })
    }

    func testBlurDestroysHighFrequencyContrast() {
        // 1px black/white stripes are the sharpest content there is; after the blur no pixel may
        // stay anywhere near pure black or white — that contrast loss is what hides text.
        let source = makeSource(width: 32, height: 32) { x, _ in x.isMultiple(of: 2) ? .black : .white }

        let patch = source.blurred(radius: 4)!.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32))!
        let pixels = rgba(of: patch.image)

        for (index, byte) in pixels.enumerated() where index % 4 != 3 {
            XCTAssertTrue((64...192).contains(byte),
                          "channel \(index % 4) at pixel \(index / 4) kept its contrast: \(byte)")
        }
    }

    func testStrongerBlurSpreadsAPointFurther() {
        // One white pixel on black: the wider the blur, the lower its surviving peak — strength
        // changes must be visibly monotonic.
        let source = makeSource(width: 33, height: 33) { x, y in
            x == 16 && y == 16 ? .white : .black
        }

        let peaks: [UInt8] = [2, 4, 8].map { radius in
            let patch = source.blurred(radius: CGFloat(radius))!
                .patch(for: CGRect(x: 16, y: 16, width: 1, height: 1))!
            return rgba(of: patch.image)[0]
        }

        XCTAssertGreaterThan(peaks[0], peaks[1])
        XCTAssertGreaterThan(peaks[1], peaks[2])
    }

    // MARK: - Variant dispatch (the one entry point preview and export share)

    func testRenderedForAPixelateVariantMatchesThePixelatePath() {
        let source = makeSource(width: 32, height: 32) { x, y in
            Gray(value: UInt8((x * 37 + y * 91) % 256))
        }
        let variant = RedactionEffect.Variant(mode: .pixelate, strength: .medium)

        let rendered = source.rendered(for: variant, displayScale: 2)!
        let pixelated = source.pixelated(
            cellSize: RedactionEffect.cellSize(for: .medium, displayScale: 2))!

        XCTAssertEqual(rgba(of: rendered.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32))!.image),
                       rgba(of: pixelated.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32))!.image))
    }

    func testRenderedForABlurVariantMatchesTheBlurPath() {
        let source = makeSource(width: 32, height: 32) { x, y in
            Gray(value: UInt8((x * 37 + y * 91) % 256))
        }
        let variant = RedactionEffect.Variant(mode: .blur, strength: .light)

        let rendered = source.rendered(for: variant, displayScale: 2)!
        let blurred = source.blurred(
            radius: RedactionEffect.blurRadius(for: .light, displayScale: 2))!

        XCTAssertEqual(rgba(of: rendered.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32))!.image),
                       rgba(of: blurred.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32))!.image))
    }

    // MARK: - Patch geometry

    func testPatchCoversExactlyTheRequestedRect() {
        let source = makeSource(width: 64, height: 48) { x, _ in x < 32 ? .black : .white }

        let patch = source.patch(for: CGRect(x: 8, y: 8, width: 24, height: 16), cellSize: 8)

        XCTAssertEqual(patch?.rect, CGRect(x: 8, y: 8, width: 24, height: 16))
        XCTAssertEqual(patch?.image.width, 24)
        XCTAssertEqual(patch?.image.height, 16)
    }

    func testPatchIsClampedToTheImageBounds() {
        let source = makeSource(width: 32, height: 32) { _, _ in .black }

        // A drag can run past the screenshot edge; only the part over the image is renderable.
        let patch = source.patch(for: CGRect(x: 24, y: -8, width: 32, height: 32), cellSize: 8)

        XCTAssertEqual(patch?.rect, CGRect(x: 24, y: 0, width: 8, height: 24))
    }

    func testPatchEntirelyOutsideTheImageIsNil() {
        let source = makeSource(width: 32, height: 32) { _, _ in .black }

        XCTAssertNil(source.patch(for: CGRect(x: 100, y: 100, width: 20, height: 20), cellSize: 8))
    }

    // MARK: - Pixelation

    func testEveryCellIsUniform() {
        // A noisy source must come out as flat cells — uniform cells are what make the content
        // unrecoverable.
        let source = makeSource(width: 32, height: 32) { x, y in
            Gray(value: UInt8((x * 37 + y * 91) % 256))
        }

        let patch = source.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32), cellSize: 8)!
        let pixels = rgba(of: patch.image)

        for cellY in 0..<4 {
            for cellX in 0..<4 {
                let first = pixel(pixels, x: cellX * 8, y: cellY * 8, rowWidth: 32)
                for y in (cellY * 8)..<(cellY * 8 + 8) {
                    for x in (cellX * 8)..<(cellX * 8 + 8) {
                        XCTAssertEqual(pixel(pixels, x: x, y: y, rowWidth: 32), first,
                                       "pixel (\(x), \(y)) differs from its cell color")
                    }
                }
            }
        }
    }

    func testCellColorIsTheAverageOfTheOriginalPixels() {
        // One 8×8 cell, left half black and right half white → mid gray.
        let source = makeSource(width: 8, height: 8) { x, _ in x < 4 ? .black : .white }

        let patch = source.patch(for: CGRect(x: 0, y: 0, width: 8, height: 8), cellSize: 8)!
        let value = rgba(of: patch.image)[0]

        XCTAssertEqual(Int(value), 127, accuracy: 1)
    }

    func testUniformContentStaysItsOwnColor() {
        let source = makeSource(width: 16, height: 16) { _, _ in Gray(value: 200) }

        let patch = source.patch(for: CGRect(x: 0, y: 0, width: 16, height: 16), cellSize: 8)!
        let pixels = rgba(of: patch.image)

        XCTAssertTrue(pixels.enumerated().allSatisfy { index, byte in
            index % 4 == 3 ? byte == 255 : byte == 200
        })
    }

    func testCellGridIsAnchoredToTheImageNotTheRect() {
        // Two patches over different rects must agree wherever they overlap — the grid hangs off the
        // image origin, so overlapping redactions render a single predictable effect and a resized
        // edge never re-colors interior cells.
        let source = makeSource(width: 32, height: 32) { x, y in
            Gray(value: UInt8((x * 53 + y * 17) % 256))
        }

        let whole = source.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32), cellSize: 8)!
        let offset = source.patch(for: CGRect(x: 5, y: 7, width: 20, height: 18), cellSize: 8)!
        let wholePixels = rgba(of: whole.image)
        let offsetPixels = rgba(of: offset.image)

        for y in 0..<18 {
            for x in 0..<20 {
                XCTAssertEqual(pixel(offsetPixels, x: x, y: y, rowWidth: 20),
                               pixel(wholePixels, x: x + 5, y: y + 7, rowWidth: 32),
                               "image pixel (\(x + 5), \(y + 7)) disagrees between the two patches")
            }
        }
    }

    // MARK: - Pixelated (the precomputed full image)

    func testPixelatedPatchIsClampedToTheImageBounds() {
        let source = makeSource(width: 32, height: 32) { _, _ in .black }
        let pixelated = source.pixelated(cellSize: 8)!

        let patch = pixelated.patch(for: CGRect(x: 24, y: -8, width: 32, height: 32))

        XCTAssertEqual(patch?.rect, CGRect(x: 24, y: 0, width: 8, height: 24))
        XCTAssertEqual(patch?.image.width, 8)
        XCTAssertEqual(patch?.image.height, 24)
    }

    func testPixelatedPatchEntirelyOutsideTheImageIsNil() {
        let source = makeSource(width: 32, height: 32) { _, _ in .black }

        XCTAssertNil(source.pixelated(cellSize: 8)!
            .patch(for: CGRect(x: 100, y: 100, width: 20, height: 20)))
    }

    func testPixelatedPatchesAreCropsOfOneSharedImage() {
        // The live preview crops this one precomputed image every drag frame, so any two patches
        // must byte-agree in their overlap — the effect can never shift as the rect changes.
        let source = makeSource(width: 32, height: 32) { x, y in
            Gray(value: UInt8((x * 53 + y * 17) % 256))
        }
        let pixelated = source.pixelated(cellSize: 8)!

        let whole = pixelated.patch(for: CGRect(x: 0, y: 0, width: 32, height: 32))!
        let offset = pixelated.patch(for: CGRect(x: 5, y: 7, width: 20, height: 18))!
        let wholePixels = rgba(of: whole.image)
        let offsetPixels = rgba(of: offset.image)

        for y in 0..<18 {
            for x in 0..<20 {
                XCTAssertEqual(pixel(offsetPixels, x: x, y: y, rowWidth: 20),
                               pixel(wholePixels, x: x + 5, y: y + 7, rowWidth: 32),
                               "image pixel (\(x + 5), \(y + 7)) disagrees between the two crops")
            }
        }
    }

    // MARK: - Helpers

    private struct Gray {
        let value: UInt8
        static let black = Gray(value: 0)
        static let white = Gray(value: 255)
    }

    /// A decoded source over a synthetic grayscale image where each pixel's value is `shade(x, y)`.
    private func makeSource(width: Int, height: Int,
                            shade: (Int, Int) -> Gray) -> RedactionEffect.Source {
        var data = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let value = shade(x, y).value
                let offset = (y * width + x) * 4
                data[offset] = value; data[offset + 1] = value; data[offset + 2] = value
            }
        }
        let context = CGContext(
            data: &data, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return RedactionEffect.Source(image: context.makeImage()!)!
    }

    private func rgba(of image: CGImage) -> [UInt8] {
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

    /// The RGBA quadruple at `(x, y)` of a decoded buffer with `rowWidth` pixels per row.
    private func pixel(_ pixels: [UInt8], x: Int, y: Int, rowWidth: Int) -> [UInt8] {
        let offset = (y * rowWidth + x) * 4
        return Array(pixels[offset..<offset + 4])
    }
}
