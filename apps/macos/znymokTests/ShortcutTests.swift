import XCTest

/// Unit tests for the pure `Shortcuts/Core` matcher (ADR 0004): plain key code + modifier values
/// in, match/no-match out. No app launch, no `NSEvent` — the Cmd+Shift+1 decision is verified
/// without the global monitor.
final class ShortcutTests: XCTestCase {

    func testCmdShift1Matches() {
        XCTAssertTrue(Shortcut.captureDefault.matches(keyCode: 0x12, modifiers: [.command, .shift]))
    }

    func testWrongKeyCodeDoesNotMatch() {
        // Cmd+Shift+2 (key code 0x13) must not trigger the Cmd+Shift+1 shortcut.
        XCTAssertFalse(Shortcut.captureDefault.matches(keyCode: 0x13, modifiers: [.command, .shift]))
    }

    func testMissingModifierDoesNotMatch() {
        // Shift+1 alone (no Command) is not the shortcut.
        XCTAssertFalse(Shortcut.captureDefault.matches(keyCode: 0x12, modifiers: [.shift]))
    }

    func testWrongModifierDoesNotMatch() {
        // Cmd+Option+1 holds the wrong second modifier.
        XCTAssertFalse(Shortcut.captureDefault.matches(keyCode: 0x12, modifiers: [.command, .option]))
    }

    func testExtraModifierDoesNotMatch() {
        // Modifiers must match exactly: Cmd+Shift+Ctrl+1 carries an extra modifier and must not fire.
        XCTAssertFalse(
            Shortcut.captureDefault.matches(keyCode: 0x12, modifiers: [.command, .shift, .control]))
    }

    func testNoModifiersDoesNotMatch() {
        XCTAssertFalse(Shortcut.captureDefault.matches(keyCode: 0x12, modifiers: []))
    }

    func testDefaultCaptureShortcutIsCmdShift1() {
        XCTAssertEqual(Shortcut.captureDefault.keyCode, 0x12)
        XCTAssertEqual(Shortcut.captureDefault.modifiers, [.command, .shift])
    }
}
