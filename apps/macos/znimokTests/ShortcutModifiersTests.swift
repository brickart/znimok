import XCTest

/// Unit tests for the one `ShortcutModifiers` conversion from raw modifier flags (`Shortcuts/Core`).
/// The bit values are the device-independent masks shared by `NSEvent.ModifierFlags` and
/// `CGEventFlags` (Apple's headers: Caps Lock 1<<16, Shift 1<<17, Control 1<<18, Option 1<<19,
/// Command 1<<20, numeric pad 1<<21, Fn 1<<23), written as literals so the test is independent of
/// both AppKit and CoreGraphics.
final class ShortcutModifiersTests: XCTestCase {

    func testEachModifierBitMapsToItsModifier() {
        XCTAssertEqual(ShortcutModifiers(rawFlags: 1 << 20), [.command])
        XCTAssertEqual(ShortcutModifiers(rawFlags: 1 << 17), [.shift])
        XCTAssertEqual(ShortcutModifiers(rawFlags: 1 << 19), [.option])
        XCTAssertEqual(ShortcutModifiers(rawFlags: 1 << 18), [.control])
    }

    func testCombinedFlagsMapToTheWholeSet() {
        XCTAssertEqual(ShortcutModifiers(rawFlags: (1 << 20) | (1 << 17)), [.command, .shift])
    }

    func testNoFlagsIsEmpty() {
        XCTAssertEqual(ShortcutModifiers(rawFlags: 0), [])
    }

    func testCapsLockFnAndNumericPadNeverReachTheCombo() {
        // ⌘⇧ held with Caps Lock on, Fn and the numeric-pad flag set (and a device-dependent low bit).
        let noisy: UInt64 = (1 << 20) | (1 << 17) | (1 << 16) | (1 << 23) | (1 << 21) | 0x8
        let modifiers = ShortcutModifiers(rawFlags: noisy)
        XCTAssertEqual(modifiers, [.command, .shift])
        // So the default ⌘⇧1 hotkey still matches with Caps Lock on.
        XCTAssertTrue(Shortcut.captureDefault.matches(keyCode: 0x12, modifiers: modifiers))
    }
}
