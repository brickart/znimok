import AppKit
import XCTest
@testable import Znymok

/// Unit tests for the pure `Activation` rule (ADR 0004): it maps the count of open
/// Znymok windows to an activation policy so the Dock icon shows only while a window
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

/// Tests for which windows count toward the Dock-icon flip (`AppDelegate.activationPolicy(for:)`).
/// Drives the real filter against window stubs — no app launch, nothing shown on screen — so the
/// on/off flip is verified deterministically rather than only by eye.
@MainActor
final class ActivationPolicyForWindowsTests: XCTestCase {
    func testNoWindowsIsAccessory() {
        XCTAssertEqual(AppDelegate.activationPolicy(for: []), .accessory)
    }

    func testAVisibleMainCapableWindowIsRegular() {
        let window = StubWindow(visible: true, canBecomeMain: true)
        XCTAssertEqual(AppDelegate.activationPolicy(for: [window]), .regular)
    }

    func testAHiddenWindowDoesNotCount() {
        let window = StubWindow(visible: false, canBecomeMain: true)
        XCTAssertEqual(AppDelegate.activationPolicy(for: [window]), .accessory)
    }

    func testANonMainWindowDoesNotCount() {
        // A status-item / menu-bar window is visible but can't become main; it must not pull
        // the Dock icon up.
        let statusItemLike = StubWindow(visible: true, canBecomeMain: false)
        XCTAssertEqual(AppDelegate.activationPolicy(for: [statusItemLike]), .accessory)
    }

    func testCountsMixedWindows() {
        let windows = [
            StubWindow(visible: true, canBecomeMain: false),  // status item — ignored
            StubWindow(visible: false, canBecomeMain: true),  // hidden — ignored
            StubWindow(visible: true, canBecomeMain: true),   // a real open window — counts
        ]
        XCTAssertEqual(AppDelegate.activationPolicy(for: windows), .regular)
    }
}
