import XCTest
@testable import Znymok

final class ScreenshotShortcutTests: XCTestCase {
    func test_developmentDefault_isCommandShift1() {
        let shortcut = ScreenshotShortcut.developmentDefault
        XCTAssertEqual(shortcut.character, "1")
        XCTAssertTrue(shortcut.modifiers.contains(.command))
        XCTAssertTrue(shortcut.modifiers.contains(.shift))
        XCTAssertFalse(shortcut.modifiers.contains(.control))
        XCTAssertFalse(shortcut.modifiers.contains(.option))
    }

    func test_displayString_rendersModifiersInCanonicalOrderThenKey() {
        XCTAssertEqual(ScreenshotShortcut.developmentDefault.displayString, "⇧⌘1")

        let allModifiers = ScreenshotShortcut(
            keyCode: 8,
            character: "c",
            modifiers: [.control, .option, .shift, .command]
        )
        XCTAssertEqual(allModifiers.displayString, "⌃⌥⇧⌘C")
    }

    func test_isValid_requiresANonShiftModifierAndAKey() {
        XCTAssertTrue(ScreenshotShortcut.developmentDefault.isValid)

        let shiftOnly = ScreenshotShortcut(keyCode: 18, character: "1", modifiers: [.shift])
        XCTAssertFalse(shiftOnly.isValid)

        let noModifier = ScreenshotShortcut(keyCode: 18, character: "1", modifiers: [])
        XCTAssertFalse(noModifier.isValid)

        let noKey = ScreenshotShortcut(keyCode: 0, character: "", modifiers: [.command])
        XCTAssertFalse(noKey.isValid)
    }

    func test_codable_roundTripPreservesValue() throws {
        let original = ScreenshotShortcut(keyCode: 15, character: "r", modifiers: [.command, .option])
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ScreenshotShortcut.self, from: data)
        XCTAssertEqual(decoded, original)
    }
}
