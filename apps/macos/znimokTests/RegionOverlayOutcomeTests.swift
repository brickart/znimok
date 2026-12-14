import XCTest
import CoreGraphics

/// Unit tests for the Capture Overlay's pure decision seam (ADR 0004): an input event — a completed
/// drag, Escape, or a resign-key — plus the active display's point bounds/scale in, a
/// `.commit(RegionSelection)` or `.cancel` out. The `RegionOverlayView` / `RegionOverlayWindowController`
/// shells feed raw mouse/key/focus events through this seam so the commit and every silent-cancel
/// transition are verified without a window or ScreenCaptureKit. No window, no ScreenCaptureKit.
final class RegionOverlayOutcomeTests: XCTestCase {

    private let displayBounds = CGRect(x: 0, y: 0, width: 1440, height: 900)

    // MARK: Valid drag → commit with the normalized selection (the Slice 2 deliverable)

    func testValidDownRightDragCommitsNormalizedSelection() {
        let outcome = RegionOverlay.outcome(for: .dragCompleted(
            from: CGPoint(x: 100, y: 50), to: CGPoint(x: 740, y: 410),
            displayBounds: displayBounds, scale: 2))

        XCTAssertEqual(outcome, .commit(RegionSelection(from: CGPoint(x: 100, y: 50),
                                                        to: CGPoint(x: 740, y: 410))))
    }

    func testValidUpLeftDragCommitsSameOriginPositiveSelection() {
        // Dragging the other way across the same rectangle commits an identical selection.
        let outcome = RegionOverlay.outcome(for: .dragCompleted(
            from: CGPoint(x: 740, y: 410), to: CGPoint(x: 100, y: 50),
            displayBounds: displayBounds, scale: 2))

        XCTAssertEqual(outcome, .commit(RegionSelection(from: CGPoint(x: 100, y: 50),
                                                        to: CGPoint(x: 740, y: 410))))
    }

    func testCommitClampsDragSpillingPastDisplayEdges() {
        let outcome = RegionOverlay.outcome(for: .dragCompleted(
            from: CGPoint(x: 1400, y: 800), to: CGPoint(x: 1600, y: 1000),
            displayBounds: displayBounds, scale: 2))

        let clamped = RegionSelection(from: CGPoint(x: 1400, y: 800), to: CGPoint(x: 1600, y: 1000))
            .clamped(to: displayBounds)
        XCTAssertEqual(outcome, .commit(clamped))
    }

    // MARK: Below the 6-output-pixel floor → silent cancel (guards the commit; a Slice 3 cancel path)

    func testSubThresholdDragCancels() {
        // 5 × 6 output px at @1x — under the floor on one axis.
        let outcome = RegionOverlay.outcome(for: .dragCompleted(
            from: .zero, to: CGPoint(x: 5, y: 6),
            displayBounds: displayBounds, scale: 1))

        XCTAssertEqual(outcome, .cancel)
    }

    func testSubThresholdDragCancelsAtRetinaScale() {
        // 2.9 × 2.9 pt is 5.8 × 5.8 output px at @2x — just under the 6-output-pixel floor.
        let outcome = RegionOverlay.outcome(for: .dragCompleted(
            from: CGPoint(x: 100, y: 100), to: CGPoint(x: 102.9, y: 102.9),
            displayBounds: displayBounds, scale: 2))

        XCTAssertEqual(outcome, .cancel)
    }

    func testZeroSizeClickCancels() {
        let outcome = RegionOverlay.outcome(for: .dragCompleted(
            from: CGPoint(x: 200, y: 200), to: CGPoint(x: 200, y: 200),
            displayBounds: displayBounds, scale: 2))

        XCTAssertEqual(outcome, .cancel)
    }

    // MARK: Non-drag back-out paths → silent cancel (Slice 3 hardening)

    func testEscapeCancels() {
        XCTAssertEqual(RegionOverlay.outcome(for: .escape), .cancel)
    }

    func testResignKeyCancels() {
        XCTAssertEqual(RegionOverlay.outcome(for: .resignedKey), .cancel)
    }
}
