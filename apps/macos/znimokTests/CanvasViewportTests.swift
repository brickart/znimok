import XCTest
import CoreGraphics

/// Unit tests for the pure `CanvasViewport` — Basic Zoom over the `CanvasTransform` mapping
/// (ADR 0007): opening at fit, pixel-perfect 100%, discrete zoom steps, scale clamping,
/// anchor-point zoom, and clamped panning. No app launch.
final class CanvasViewportTests: XCTestCase {

    /// A full-screen Retina capture (2880×1800 px @2x) in a canvas whose usable area is
    /// 1296×830 pt after the 24 pt inset — fit is width-bound at exactly 90%.
    private func fullScreenViewport() -> CanvasViewport {
        CanvasViewport.opening(
            imagePixelSize: CGSize(width: 2880, height: 1800),
            displayScale: 2,
            canvasSize: CGSize(width: 1344, height: 878),
            inset: 24)
    }

    func testOpensAtFitReadingAboutNinetyPercentForFullScreenRetinaCapture() {
        let viewport = fullScreenViewport()

        XCTAssertEqual(viewport.zoomPercent, 90, accuracy: 0.01)
        XCTAssertEqual(viewport.scale, 0.45, accuracy: 0.0001)
    }

    func testOpensCenteredWithTheInsetPreserved() {
        let viewport = fullScreenViewport()

        // Drawn 1296×810 pt: width fills the usable area exactly, height centers in 830 pt.
        XCTAssertEqual(viewport.origin.x, 24, accuracy: 0.0001)
        XCTAssertEqual(viewport.origin.y, 34, accuracy: 0.0001)
    }

    func testSmallCaptureOpensAtNaturalSizeWhichIsOneHundredPercent() {
        let viewport = CanvasViewport.opening(
            imagePixelSize: CGSize(width: 400, height: 300),
            displayScale: 2,
            canvasSize: CGSize(width: 1000, height: 1000),
            inset: 24)

        XCTAssertEqual(viewport.zoomPercent, 100, accuracy: 0.01)
        XCTAssertEqual(viewport.scale, 0.5, accuracy: 0.0001)
    }

    // MARK: - Zoom controls

    func testActualSizeIsPixelPerfectOneImagePixelPerDevicePixel() {
        var viewport = fullScreenViewport()

        viewport.zoomToActualSize()

        XCTAssertEqual(viewport.zoomPercent, 100, accuracy: 0.01)
        // Drawn size × display scale == device pixels == image pixels, exactly.
        XCTAssertEqual(viewport.contentSize.width * viewport.displayScale, 2880, accuracy: 0.0001)
        XCTAssertEqual(viewport.contentSize.height * viewport.displayScale, 1800, accuracy: 0.0001)
    }

    func testZoomInStepsUpTheDiscreteLadderFromFit() {
        var viewport = fullScreenViewport()

        viewport.zoomIn()
        XCTAssertEqual(viewport.zoomPercent, 100, accuracy: 0.01)
        viewport.zoomIn()
        XCTAssertEqual(viewport.zoomPercent, 150, accuracy: 0.01)
    }

    func testZoomOutStepsDownAndClampsAtFit() {
        var viewport = fullScreenViewport()
        viewport.zoomIn() // 100%

        viewport.zoomOut()
        XCTAssertEqual(viewport.zoomPercent, 90, accuracy: 0.01) // back to fit, not 75%

        viewport.zoomOut()
        XCTAssertEqual(viewport.zoomPercent, 90, accuracy: 0.01) // fit is the floor
    }

    func testZoomInClampsAtEightHundredPercent() {
        var viewport = fullScreenViewport()

        for _ in 0..<20 { viewport.zoomIn() }

        XCTAssertEqual(viewport.zoomPercent, 800, accuracy: 0.01)
    }

    func testZoomToFitReturnsToTheCenteredFitState() {
        var viewport = fullScreenViewport()
        let opened = viewport
        viewport.zoomIn()
        viewport.zoomIn()

        viewport.zoomToFit()

        XCTAssertEqual(viewport, opened)
    }

    func testMagnifyKeepsTheImagePixelUnderTheAnchorFixed() {
        var viewport = fullScreenViewport()
        viewport.zoomToActualSize() // overflows both axes, so panning is free around the anchor
        let anchor = CGPoint(x: 672, y: 439)
        let pixelUnderAnchor = viewport.transform.imagePixel(
            fromCanvasPoint: CGPoint(x: anchor.x - viewport.origin.x, y: anchor.y - viewport.origin.y))

        viewport.magnify(by: 1.5, anchor: anchor)

        let after = viewport.transform.imagePixel(
            fromCanvasPoint: CGPoint(x: anchor.x - viewport.origin.x, y: anchor.y - viewport.origin.y))
        XCTAssertEqual(after.x, pixelUnderAnchor.x, accuracy: 1)
        XCTAssertEqual(after.y, pixelUnderAnchor.y, accuracy: 1)
    }

    func testMagnifyClampsToTheFitFloorAndEightHundredCeiling() {
        var viewport = fullScreenViewport()

        viewport.magnify(by: 0.1, anchor: CGPoint(x: 672, y: 439))
        XCTAssertEqual(viewport.zoomPercent, 90, accuracy: 0.01)

        viewport.magnify(by: 100, anchor: CGPoint(x: 672, y: 439))
        XCTAssertEqual(viewport.zoomPercent, 800, accuracy: 0.01)
    }

    // MARK: - Panning

    func testScrollPansAndClampsToTheImageEdges() {
        var viewport = fullScreenViewport()
        viewport.zoomToActualSize() // 1440×900 pt drawn — overflows both axes

        viewport.scroll(by: CGSize(width: 10_000, height: 10_000))
        XCTAssertEqual(viewport.origin.x, 24, accuracy: 0.0001) // image edge stops at the inset
        XCTAssertEqual(viewport.origin.y, 24, accuracy: 0.0001)

        viewport.scroll(by: CGSize(width: -10_000, height: -10_000))
        XCTAssertEqual(viewport.origin.x, 1344 - 24 - 1440, accuracy: 0.0001)
        XCTAssertEqual(viewport.origin.y, 878 - 24 - 900, accuracy: 0.0001)
    }

    func testScrollLeavesANonOverflowingAxisCentered() {
        var viewport = fullScreenViewport() // at fit nothing overflows

        viewport.scroll(by: CGSize(width: -300, height: -300))

        XCTAssertEqual(viewport.origin.x, 24, accuracy: 0.0001)
        XCTAssertEqual(viewport.origin.y, 34, accuracy: 0.0001)
    }

    func testOriginAlwaysLandsOnTheDevicePixelGrid() {
        var viewport = fullScreenViewport()
        viewport.magnify(by: 1.337, anchor: CGPoint(x: 311, y: 277))
        viewport.scroll(by: CGSize(width: -10.37, height: -7.77))

        let deviceX = viewport.origin.x * viewport.displayScale
        let deviceY = viewport.origin.y * viewport.displayScale
        XCTAssertEqual(deviceX, deviceX.rounded(), accuracy: 0.0001)
        XCTAssertEqual(deviceY, deviceY.rounded(), accuracy: 0.0001)
    }

    // MARK: - Canvas resize

    func testResizingTheCanvasWhileAtFitStaysAtFit() {
        var viewport = fullScreenViewport()

        viewport.canvasResized(to: CGSize(width: 1000, height: 878))

        XCTAssertEqual(viewport.scale, viewport.fitScale, accuracy: 0.0001)
        XCTAssertLessThan(viewport.zoomPercent, 90) // a narrower window means a smaller fit
    }

    func testResizingTheCanvasWhileZoomedKeepsTheScaleAndReclampsTheOrigin() {
        var viewport = fullScreenViewport()
        viewport.zoomToActualSize()
        viewport.scroll(by: CGSize(width: -10_000, height: 0)) // pinned to the right edge

        viewport.canvasResized(to: CGSize(width: 2000, height: 878))

        // The width no longer overflows at 100%, so the axis re-centers; the zoom itself holds.
        XCTAssertEqual(viewport.zoomPercent, 100, accuracy: 0.01)
        XCTAssertEqual(viewport.origin.x, (2000 - 1440) / 2, accuracy: 0.0001)
    }

    // MARK: - Content bounds (Crop, ADR 0010)

    func testSettingACropContentReFitsToThatRegion() {
        var viewport = fullScreenViewport()
        viewport.zoomToActualSize() // zoom in, away from fit

        viewport.setContent(CGRect(x: 400, y: 300, width: 800, height: 600))

        // Committing/undoing a crop re-fits — the scale snaps back to the new content's fit.
        XCTAssertEqual(viewport.scale, viewport.fitScale, accuracy: 0.0001)
    }

    func testContentSizeTracksTheCropRegionNotTheFullImage() {
        var viewport = fullScreenViewport()
        let fullContentWidth = viewport.contentSize.width

        viewport.setContent(CGRect(x: 0, y: 0, width: 1440, height: 900))

        XCTAssertLessThan(viewport.contentSize.width, fullContentWidth)
    }

    func testActualSizeIsPixelPerfectOnTheCropPixels() {
        var viewport = fullScreenViewport()
        viewport.setContent(CGRect(x: 100, y: 100, width: 1000, height: 500))

        viewport.zoomToActualSize()

        XCTAssertEqual(viewport.zoomPercent, 100, accuracy: 0.01)
        // Drawn content × display scale == the crop's device pixels, exactly.
        XCTAssertEqual(viewport.contentSize.width * viewport.displayScale, 1000, accuracy: 0.0001)
        XCTAssertEqual(viewport.contentSize.height * viewport.displayScale, 500, accuracy: 0.0001)
    }

    func testSettingTheSameContentKeepsZoomAndPanLive() {
        var viewport = fullScreenViewport()
        viewport.zoomToActualSize()
        viewport.scroll(by: CGSize(width: -100, height: 0))
        let before = viewport

        viewport.setContent(viewport.contentRect) // a redundant sync must not disturb the viewport

        XCTAssertEqual(viewport, before)
    }

    func testImageOriginAccountsForTheCropOffset() {
        var viewport = fullScreenViewport()
        viewport.setContent(CGRect(x: 200, y: 100, width: 800, height: 600))

        // The full image's top-left sits back by the crop offset so the crop rect aligns to `origin`.
        XCTAssertEqual(viewport.imageOrigin.x, viewport.origin.x - 200 * viewport.scale, accuracy: 0.0001)
        XCTAssertEqual(viewport.imageOrigin.y, viewport.origin.y - 100 * viewport.scale, accuracy: 0.0001)
    }
}
