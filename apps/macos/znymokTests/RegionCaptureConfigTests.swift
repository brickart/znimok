import XCTest
import CoreGraphics

/// Unit tests for the pure `Capture/Core` region-config derivation (ADR 0004): a `RegionSelection` +
/// display scale + windows-to-hide in, the `sourceRect` / pixel dims / exclusion set out. This is the
/// seam that lets `CaptureLive`'s ScreenCaptureKit wiring stay a thin, hand-run-verified shell — the
/// geometry is asserted here without invoking ScreenCaptureKit.
final class RegionCaptureConfigTests: XCTestCase {

    func testDerivesSourceRectAndRetinaPixelDims() {
        let selection = RegionSelection(from: CGPoint(x: 100, y: 50), to: CGPoint(x: 740, y: 410))
        let config = RegionCaptureConfig.derive(selection: selection, scale: 2)

        XCTAssertEqual(config.sourceRect, CGRect(x: 100, y: 50, width: 640, height: 360))
        XCTAssertEqual(config.pixelWidth, 1280)
        XCTAssertEqual(config.pixelHeight, 720)
    }

    func testDerivesOneToOnePixelDimsAtOneX() {
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 400, y: 300))
        let config = RegionCaptureConfig.derive(selection: selection, scale: 1)

        XCTAssertEqual(config.pixelWidth, 400)
        XCTAssertEqual(config.pixelHeight, 300)
    }

    func testExclusionSetIsEmptyByDefault() {
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 100, y: 100))
        let config = RegionCaptureConfig.derive(selection: selection, scale: 2)
        XCTAssertEqual(config.excludedWindowIDs, [])
    }

    func testExcludedWindowsFlowThroughToConfig() {
        // The Capture Overlay window (Slice 2) is excluded by ID so its chrome never bakes into the shot.
        let selection = RegionSelection(from: .zero, to: CGPoint(x: 100, y: 100))
        let overlayWindowID: CGWindowID = 42
        let config = RegionCaptureConfig.derive(selection: selection,
                                                scale: 2,
                                                excludingWindowIDs: [overlayWindowID])
        XCTAssertEqual(config.excludedWindowIDs, [overlayWindowID])
    }
}
