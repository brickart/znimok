import XCTest
import CoreGraphics

/// Unit tests for the pure `CanvasTransform` (ADR 0007): the fit-scale that maps image pixels to
/// canvas points and back. No app launch — the mapping a future zoom slots into is verified
/// deterministically.
final class CanvasTransformTests: XCTestCase {

    func testImagePixelToCanvasPointRoundTrips() {
        let transform = CanvasTransform(imagePixelSize: CGSize(width: 2880, height: 1800), scale: 0.5)
        let pixel = CGPoint(x: 137, y: 902)

        let roundTripped = transform.imagePixel(
            fromCanvasPoint: transform.canvasPoint(fromImagePixel: pixel))

        XCTAssertEqual(roundTripped.x, pixel.x, accuracy: 0.0001)
        XCTAssertEqual(roundTripped.y, pixel.y, accuracy: 0.0001)
    }

    func testSmallRetinaCaptureFitsAtNaturalPointSize() {
        // 400×300 px @2x → natural 200×150 pt; plenty of room, so it stays 1:1 (never enlarged).
        let transform = CanvasTransform.fitting(
            imagePixelSize: CGSize(width: 400, height: 300),
            displayScale: 2,
            availablePointSize: CGSize(width: 1000, height: 1000))

        XCTAssertEqual(transform.scale, 0.5, accuracy: 0.0001)
        XCTAssertEqual(transform.canvasPointSize.width, 200, accuracy: 0.0001)
        XCTAssertEqual(transform.canvasPointSize.height, 150, accuracy: 0.0001)
    }

    func testLargeCaptureShrinksToFitTheAvailableArea() {
        // 2880×1800 px @2x → natural 1440×900 pt; width is the binding constraint at 1000 pt.
        let transform = CanvasTransform.fitting(
            imagePixelSize: CGSize(width: 2880, height: 1800),
            displayScale: 2,
            availablePointSize: CGSize(width: 1000, height: 900))

        XCTAssertEqual(transform.canvasPointSize.width, 1000, accuracy: 0.0001)
        XCTAssertEqual(transform.canvasPointSize.height, 625, accuracy: 0.0001)
        // Aspect ratio is preserved through the fit.
        XCTAssertEqual(transform.canvasPointSize.width / transform.canvasPointSize.height,
                       2880.0 / 1800.0, accuracy: 0.0001)
    }
}
