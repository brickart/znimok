import XCTest

/// Unit tests for the pure `Capture/Core` Capture Preview label (ADR 0004): pixel dimensions and
/// scale in, the verification string out. No app launch, no real capture — the label a developer
/// reads to confirm Retina scaling is verified deterministically.
final class CapturePreviewTests: XCTestCase {

    func testLabelShowsPixelDimensionsAndRetinaScale() {
        let metrics = CapturedImageMetrics(pixelWidth: 2880, pixelHeight: 1800, scale: 2)
        XCTAssertEqual(metrics.label, "2880 × 1800 px · @2x")
    }

    func testLabelShowsOneXForNonRetinaDisplay() {
        let metrics = CapturedImageMetrics(pixelWidth: 1440, pixelHeight: 900, scale: 1)
        XCTAssertEqual(metrics.label, "1440 × 900 px · @1x")
    }

    func testLabelKeepsOneDecimalForFractionalScale() {
        let metrics = CapturedImageMetrics(pixelWidth: 1280, pixelHeight: 800, scale: 1.5)
        XCTAssertEqual(metrics.label, "1280 × 800 px · @1.5x")
    }
}
