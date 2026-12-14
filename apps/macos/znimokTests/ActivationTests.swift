import AppKit
import XCTest

/// Unit tests for the pure `Activation` rule (ADR 0004): it maps the count of open
/// Znimok windows to an activation policy so the Dock icon shows only while a window
/// is open. No app launch, no AppKit window — just inputs in, policy out.
final class ActivationTests: XCTestCase {
    func testZeroOpenWindowsIsAccessory() {
        XCTAssertEqual(Activation.policy(forOpenWindowCount: 0), .accessory)
    }

    func testOneOpenWindowIsRegular() {
        XCTAssertEqual(Activation.policy(forOpenWindowCount: 1), .regular)
    }

    func testManyOpenWindowsIsRegular() {
        XCTAssertEqual(Activation.policy(forOpenWindowCount: 5), .regular)
    }
}

/// A window whose `isVisible` / `canBecomeMain` are fixed, so the activation filter can be
/// tested without ever displaying a window (displaying one perturbs the test host app).
private final class StubWindow: NSWindow {
    private let stubIsVisible: Bool
    private let stubCanBecomeMain: Bool

    init(visible: Bool, canBecomeMain: Bool) {
        self.stubIsVisible = visible
        self.stubCanBecomeMain = canBecomeMain
        super.init(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                   styleMask: [.titled],
                   backing: .buffered,
                   defer: true)
    }

    override var isVisible: Bool { stubIsVisible }
    override var canBecomeMain: Bool { stubCanBecomeMain }
}

/// Tests for which windows count toward the Dock-icon flip (`Activation.policy(forWindows:)`).
/// Drives the real filter against window stubs — no app launch, nothing shown on screen — so the
/// on/off flip is verified deterministically rather than only by eye.
@MainActor
final class ActivationPolicyForWindowsTests: XCTestCase {
    func testNoWindowsIsAccessory() {
        XCTAssertEqual(Activation.policy(forWindows: []), .accessory)
    }

    func testAVisibleMainCapableWindowIsRegular() {
        let window = StubWindow(visible: true, canBecomeMain: true)
        XCTAssertEqual(Activation.policy(forWindows: [window]), .regular)
    }

    func testAHiddenWindowDoesNotCount() {
        let window = StubWindow(visible: false, canBecomeMain: true)
        XCTAssertEqual(Activation.policy(forWindows: [window]), .accessory)
    }

    func testANonMainWindowDoesNotCount() {
        // A status-item / menu-bar window is visible but can't become main; it must not pull
        // the Dock icon up.
        let statusItemLike = StubWindow(visible: true, canBecomeMain: false)
        XCTAssertEqual(Activation.policy(forWindows: [statusItemLike]), .accessory)
    }

    func testCountsMixedWindows() {
        let windows = [
            StubWindow(visible: true, canBecomeMain: false),  // status item — ignored
            StubWindow(visible: false, canBecomeMain: true),  // hidden — ignored
            StubWindow(visible: true, canBecomeMain: true),   // a real open window — counts
        ]
        XCTAssertEqual(Activation.policy(forWindows: windows), .regular)
    }
}
