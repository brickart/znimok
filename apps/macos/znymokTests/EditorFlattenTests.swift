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

    // MARK: - Helpers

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
