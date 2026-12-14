import XCTest

/// Unit tests for the pure `Shortcuts/Core` `ShortcutValidation` (ADR 0004): a candidate (keyCode,
/// modifiers) in, a `.valid` / `.needsModifier` / `.reserved(name)` verdict out. No `NSEvent`, no app
/// launch — the Shortcut Recorder's accept/reject/warn rules are verified without the Settings window.
final class ShortcutValidationTests: XCTestCase {

    // MARK: needsModifier — a qualifying modifier (Cmd/Control/Option) is required

    func testBareKeyNeedsModifier() {
        // The "1" key with nothing held would fire on ordinary typing.
        XCTAssertEqual(ShortcutValidation.validate(keyCode: 0x12, modifiers: []), .needsModifier)
    }

    func testBareShiftNeedsModifier() {
        // Shift alone does not qualify — Shift+1 is just "!".
        XCTAssertEqual(ShortcutValidation.validate(keyCode: 0x12, modifiers: [.shift]), .needsModifier)
    }

    // MARK: valid

    func testCmdShift1IsValid() {
        // The default combo: Shift alongside Command qualifies.
        XCTAssertEqual(ShortcutValidation.validate(keyCode: 0x12, modifiers: [.command, .shift]), .valid)
    }

    func testPlainCmdLetterIsValid() {
        // Cmd+J (key code 0x26) — a qualifying modifier, not a reserved combo.
        XCTAssertEqual(ShortcutValidation.validate(keyCode: 0x26, modifiers: [.command]), .valid)
    }

    func testControlAloneQualifies() {
        // Control is a qualifying modifier on its own.
        XCTAssertEqual(ShortcutValidation.validate(keyCode: 0x26, modifiers: [.control]), .valid)
    }

    func testOptionAloneQualifies() {
        // Option is a qualifying modifier on its own.
        XCTAssertEqual(ShortcutValidation.validate(keyCode: 0x26, modifiers: [.option]), .valid)
    }

    // MARK: reserved — known macOS screenshot / Spaces combos warn (named), never rejected

    func testCmdShift3IsReserved() {
        assertReserved(keyCode: 0x14, modifiers: [.command, .shift])
    }

    func testCmdShift4IsReserved() {
        assertReserved(keyCode: 0x15, modifiers: [.command, .shift])
    }

    func testCmdShift5IsReserved() {
        assertReserved(keyCode: 0x17, modifiers: [.command, .shift])
    }

    func testCmdShift6IsReserved() {
        assertReserved(keyCode: 0x16, modifiers: [.command, .shift])
    }

    func testControlLeftArrowIsReserved() {
        // Spaces: move one space left.
        assertReserved(keyCode: 0x7B, modifiers: [.control])
    }

    func testControlRightArrowIsReserved() {
        // Spaces: move one space right.
        assertReserved(keyCode: 0x7C, modifiers: [.control])
    }

    func testReservedRequiresExactModifiers() {
        // Cmd+Shift+4 is reserved, but adding Control makes it a different, unclaimed combo.
        XCTAssertEqual(
            ShortcutValidation.validate(keyCode: 0x15, modifiers: [.command, .shift, .control]), .valid)
    }

    private func assertReserved(keyCode: UInt16, modifiers: ShortcutModifiers,
                                file: StaticString = #filePath, line: UInt = #line) {
        guard case .reserved = ShortcutValidation.validate(keyCode: keyCode, modifiers: modifiers) else {
            XCTFail("expected .reserved for keyCode \(keyCode)", file: file, line: line)
            return
        }
    }
}
