import Foundation

/// Pure mapping from a `Shortcut` to its menu-style glyph string (e.g. Cmd+Shift+1 → `⌘⇧1`), shown
/// read-only in the Settings shortcut row this slice and reused by the Shortcut Recorder in Slice 2.
/// Kept in `Core` (ADR 0004) so the modifier ordering and key rendering are unit-tested without any
/// event framework. Modifier order is stable — Command, Control, Option, Shift — matching the
/// `⌘⇧1` form used throughout the PRD.
extension Shortcut {
    /// The shortcut as modifier glyphs followed by the key glyph, e.g. `⌘⇧1`.
    var glyphs: String {
        modifierGlyphs + keyGlyph
    }

    private var modifierGlyphs: String {
        var result = ""
        if modifiers.contains(.command) { result += "⌘" }
        if modifiers.contains(.control) { result += "⌃" }
        if modifiers.contains(.option) { result += "⌥" }
        if modifiers.contains(.shift) { result += "⇧" }
        return result
    }

    /// The printable key for the hardware key code. Unknown codes fall back to the raw code so the
    /// row is never blank.
    private var keyGlyph: String {
        Shortcut.keyGlyphs[keyCode] ?? "Key \(keyCode)"
    }

    /// Hardware key codes (US layout) for the keys a shortcut can realistically use — the number row
    /// and the letters — to their printed character. The set the Shortcut Recorder accepts in Slice 2
    /// lives in the same space.
    private static let keyGlyphs: [UInt16: String] = [
        // Number row
        0x12: "1", 0x13: "2", 0x14: "3", 0x15: "4", 0x17: "5",
        0x16: "6", 0x1A: "7", 0x1C: "8", 0x19: "9", 0x1D: "0",
        // Letters
        0x00: "A", 0x0B: "B", 0x08: "C", 0x02: "D", 0x0E: "E",
        0x03: "F", 0x05: "G", 0x04: "H", 0x22: "I", 0x26: "J",
        0x28: "K", 0x25: "L", 0x2E: "M", 0x2D: "N", 0x1F: "O",
        0x23: "P", 0x0C: "Q", 0x0F: "R", 0x01: "S", 0x11: "T",
        0x20: "U", 0x09: "V", 0x0D: "W", 0x07: "X", 0x10: "Y",
        0x06: "Z",
    ]
}
