import AppKit
import XCTest

/// Tests for `UpdateActivation` — the pure tracker behind the Auto-Update activation bump
/// (ADR 0004). Verifies the bump/restore bookkeeping that lets Sparkle's update UI surface
/// from the accessory app without launching Sparkle.
final class UpdateActivationTests: XCTestCase {
    func testBeginShowingBumpsToRegularAndCapturesRestingPolicy() {
        var activation = UpdateActivation()
        let policy = activation.beginShowing(current: .accessory)
        XCTAssertEqual(policy, .regular, "Update UI must show as .regular so it can come forward")
        XCTAssertTrue(activation.isShowingUpdateUI)
    }

    func testEndShowingRestoresTheCapturedRestingPolicy() {
        var activation = UpdateActivation()
        _ = activation.beginShowing(current: .accessory)
        let restored = activation.endShowing()
        XCTAssertEqual(restored, .accessory, "Restore must return to the resting policy, not a hard-coded one")
        XCTAssertFalse(activation.isShowingUpdateUI)
    }

    func testRestoresToRegularWhenAWindowWasAlreadyOpen() {
        // A Settings window open at bump time means the resting policy is already .regular;
        // restoring must keep it .regular, not drop the Dock icon out from under the window.
        var activation = UpdateActivation()
        _ = activation.beginShowing(current: .regular)
        XCTAssertEqual(activation.endShowing(), .regular)
    }

    func testNestedBeginShowingIsIdempotentAndKeepsTheOriginalRestingPolicy() {
        // Sparkle can announce several "will show" phases within one update session before a
        // single "will finish"; the bump must happen once and remember the original resting
        // policy, not overwrite it with the already-bumped .regular.
        var activation = UpdateActivation()
        _ = activation.beginShowing(current: .accessory)
        let second = activation.beginShowing(current: .regular)
        XCTAssertNil(second, "A nested bump has nothing to change")
        XCTAssertEqual(activation.endShowing(), .accessory)
    }

    func testEndShowingWithoutAnActiveBumpDoesNothing() {
        var activation = UpdateActivation()
        XCTAssertNil(activation.endShowing(), "No bump active → leave the policy untouched")
        XCTAssertFalse(activation.isShowingUpdateUI)
    }
}
