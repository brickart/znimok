import XCTest

/// Unit tests for the pure `Shortcuts/Core` display formatting and `Shortcut` Codable round-trip
/// (ADR 0004): a `Shortcut` value in, its glyph string out — no event framework, no app launch. The
/// read-only Settings shortcut row renders exactly this string.
final class ShortcutDisplayTests: XCTestCase {

    func testCmdShift1RendersAsGlyphs() {
        XCTAssertEqual(Shortcut.captureDefault.glyphs, "⌘⇧1")
    }

    func testCmdLetterRendersUppercaseKey() {
        // Cmd+S (key code 0x01).
        XCTAssertEqual(Shortcut(keyCode: 0x01, modifiers: [.command]).glyphs, "⌘S")
    }

    func testModifierOrderingIsStable() {
        // All four modifiers render Command, Control, Option, Shift regardless of insertion order.
        let shortcut = Shortcut(keyCode: 0x12, modifiers: [.shift, .option, .control, .command])
        XCTAssertEqual(shortcut.glyphs, "⌘⌃⌥⇧1")
    }

    func testNumberRowKeyRenders() {
        // Cmd+Shift+4 (key code 0x15).
        XCTAssertEqual(Shortcut(keyCode: 0x15, modifiers: [.command, .shift]).glyphs, "⌘⇧4")
    }

    func testCodableRoundTripPreservesKeyCodeAndModifiers() throws {
        let original = Shortcut(keyCode: 0x12, modifiers: [.command, .shift])
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Shortcut.self, from: data)
        XCTAssertEqual(decoded, original)
    }
}
