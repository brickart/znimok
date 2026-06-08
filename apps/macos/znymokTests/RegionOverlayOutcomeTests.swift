import XCTest
import CoreGraphics

/// Unit tests for the Capture Overlay's pure commit-decision seam (ADR 0004): a completed drag (two
/// points) + the active display's point bounds/scale in, a `.commit(RegionSelection)` or `.cancel`
/// out — the same seam the `RegionOverlayView` shell feeds raw mouse events into in Slice 2, and that
/// Slice 3 extends with the Escape / resign-key cancel transitions. No window, no ScreenCaptureKit.
final class RegionOverlayOutcomeTests: XCTestCase {

    private let displayBounds = CGRect(x: 0, y: 0, width: 1440, height: 900)

    // MARK: Valid drag → commit with the normalized selection (the Slice 2 deliverable)

    func testValidDownRightDragCommitsNormalizedSelection() {
        let outcome = RegionOverlay.outcomeForDrag(
            from: CGPoint(x: 100, y: 50), to: CGPoint(x: 740, y: 410),
            displayBounds: displayBounds, scale: 2)

        XCTAssertEqual(outcome, .commit(RegionSelection(from: CGPoint(x: 100, y: 50),
                                                        to: CGPoint(x: 740, y: 410))))
    }

    func testValidUpLeftDragCommitsSameOriginPositiveSelection() {
        // Dragging the other way across the same rectangle commits an identical selection.
        let outcome = RegionOverlay.outcomeForDrag(
            from: CGPoint(x: 740, y: 410), to: CGPoint(x: 100, y: 50),
            displayBounds: displayBounds, scale: 2)

        XCTAssertEqual(outcome, .commit(RegionSelection(from: CGPoint(x: 100, y: 50),
                                                        to: CGPoint(x: 740, y: 410))))
    }

    func testCommitClampsDragSpillingPastDisplayEdges() {
        let outcome = RegionOverlay.outcomeForDrag(
            from: CGPoint(x: 1400, y: 800), to: CGPoint(x: 1600, y: 1000),
            displayBounds: displayBounds, scale: 2)

        let clamped = RegionSelection(from: CGPoint(x: 1400, y: 800), to: CGPoint(x: 1600, y: 1000))
            .clamped(to: displayBounds)
        XCTAssertEqual(outcome, .commit(clamped))
    }

    // MARK: Below the 6-output-pixel floor → silent cancel (guards the commit; hardened in Slice 3)

    func testSubThresholdDragCancels() {
        // 5 × 6 output px at @1x — under the floor on one axis.
        let outcome = RegionOverlay.outcomeForDrag(
            from: .zero, to: CGPoint(x: 5, y: 6),
            displayBounds: displayBounds, scale: 1)

        XCTAssertEqual(outcome, .cancel)
    }

    func testZeroSizeClickCancels() {
        let outcome = RegionOverlay.outcomeForDrag(
            from: CGPoint(x: 200, y: 200), to: CGPoint(x: 200, y: 200),
            displayBounds: displayBounds, scale: 2)

        XCTAssertEqual(outcome, .cancel)
    }
}
