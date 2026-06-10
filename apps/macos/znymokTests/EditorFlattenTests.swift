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

    // MARK: - Helpers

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
