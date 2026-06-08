import XCTest
import CoreGraphics

/// Unit tests for the pure `Capture/Core` selection geometry (ADR 0004): a drag (two points) + a
/// display's bounds/scale in, the normalized rect / size gate / output dims / label out. No window,
/// no ScreenCaptureKit — the drag math the overlay will rely on in Slice 2 is verified in isolation,
/// mirroring the Layer 1 `CaptureGate` / `CapturedImageMetrics` tests.
final class RegionSelectionTests: XCTestCase {

    // MARK: Drag normalization (any of the four directions → origin-positive rect)

    func testNormalizesDownRightDrag() {
        let selection = RegionSelection(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 110, y: 60))
        XCTAssertEqual(selection.rect, CGRect(x: 10, y: 10, width: 100, height: 50))
    }

    func testNormalizesUpLeftDrag() {
        let selection = RegionSelection(from: CGPoint(x: 110, y: 60), to: CGPoint(x: 10, y: 10))
        XCTAssertEqual(selection.rect, CGRect(x: 10, y: 10, width: 100, height: 50))
    }

    func testNormalizesDownLeftDrag() {
        let selection = RegionSelection(from: CGPoint(x: 110, y: 10), to: CGPoint(x: 10, y: 60))
        XCTAssertEqual(selection.rect, CGRect(x: 10, y: 10, width: 100, height: 50))
    }

    func testNormalizesUpRightDrag() {
        let selection = RegionSelection(from: CGPoint(x: 10, y: 60), to: CGPoint(x: 110, y: 10))
        XCTAssertEqual(selection.rect, CGRect(x: 10, y: 10, width: 100, height: 50))
    }

    // MARK: Clamp to the active display's point bounds

    func testClampsDragSpillingPastDisplayEdges() {
        let bounds = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let selection = RegionSelection(from: CGPoint(x: 1400, y: 800), to: CGPoint(x: 1600, y: 1000))
        XCTAssertEqual(selection.clamped(to: bounds).rect, CGRect(x: 1400, y: 800, width: 40, height: 100))
    }

    func testClampLeavesInBoundsSelectionUnchanged() {
        let bounds = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let selection = RegionSelection(from: CGPoint(x: 200, y: 200), to: CGPoint(x: 800, y: 600))
        XCTAssertEqual(selection.clamped(to: bounds).rect, CGRect(x: 200, y: 200, width: 600, height: 400))
    }

    // MARK: Below-minimum gate — 6 output px (3 pt @2x). Just-below cancels; exactly-at/above pass.

    func testGateAt1xExactlySixPixelsPasses() {
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 6, y: 6))
        XCTAssertFalse(selection.isBelowMinimum(scale: 1))
    }

    func testGateAt1xJustBelowSixPixelsCancels() {
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 5, y: 6))
        XCTAssertTrue(selection.isBelowMinimum(scale: 1))
    }

    func testGateAt2xExactlyThreePointsPasses() {
        // 3 pt × 2 = 6 output px on the dot.
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 3, y: 3))
        XCTAssertFalse(selection.isBelowMinimum(scale: 2))
    }

    func testGateAt2xJustBelowThreePointsCancels() {
        // 2.9 pt × 2 = 5.8 output px — under the 6 px floor.
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 2.9, y: 3))
        XCTAssertTrue(selection.isBelowMinimum(scale: 2))
    }

    func testGateCancelsWhenEitherAxisIsBelow() {
        // Wide but only 1 px tall — a sliver still cancels.
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 500, y: 1))
        XCTAssertTrue(selection.isBelowMinimum(scale: 1))
    }

    // MARK: Point-rect → output pixel dimensions (scale math)

    func testOutputPixelSizeScalesPointsByBackingScale() {
        let selection = RegionSelection(from: CGPoint(x: 10, y: 20), to: CGPoint(x: 110, y: 70))
        let size = selection.outputPixelSize(scale: 2)
        XCTAssertEqual(size.width, 200)
        XCTAssertEqual(size.height, 100)
    }

    func testOutputPixelSizeAtOneXEqualsPoints() {
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 1440, y: 900))
        let size = selection.outputPixelSize(scale: 1)
        XCTAssertEqual(size.width, 1440)
        XCTAssertEqual(size.height, 900)
    }

    // MARK: Badge + coordinate label formatting (mirrors `CapturedImageMetrics.label` style)

    func testSizeBadgeReportsOutputPixels() {
        // 640 × 360 pt @2x → 1280 × 720 px.
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 640, y: 360))
        XCTAssertEqual(selection.sizeBadge(scale: 2), "1280 × 720 px")
    }

    func testSizeBadgeAtOneX() {
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 1280, y: 720))
        XCTAssertEqual(selection.sizeBadge(scale: 1), "1280 × 720 px")
    }

    func testCoordinateLabelFormatsPointAsIntegers() {
        XCTAssertEqual(RegionSelection.coordinateLabel(for: CGPoint(x: 123.4, y: 456.6)), "123, 457")
    }
}
