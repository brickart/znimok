import Foundation

/// The modifier keys that make up a global shortcut, modelled independently of AppKit so the
/// shortcut value type stays unit-testable. The live recorder maps `NSEvent.ModifierFlags` onto this.
struct ShortcutModifiers: OptionSet, Codable, Hashable {
    let rawValue: Int

    static let control = ShortcutModifiers(rawValue: 1 << 0)
    static let option = ShortcutModifiers(rawValue: 1 << 1)
    static let shift = ShortcutModifiers(rawValue: 1 << 2)
    static let command = ShortcutModifiers(rawValue: 1 << 3)

    /// Modifier glyphs in canonical macOS display order (⌃⌥⇧⌘).
    var symbols: String {
        var result = ""
        if contains(.control) { result += "⌃" }
        if contains(.option) { result += "⌥" }
        if contains(.shift) { result += "⇧" }
        if contains(.command) { result += "⌘" }
        return result
    }
}

/// The configurable Screenshot Shortcut used to start Region Capture.
///
/// A pure value type: it carries the captured key plus its modifiers and knows how to display and
/// validate itself, but holds no AppKit/Carbon state. Registering it as a real global hotkey is a
/// native concern owned by the app shell, kept out of here so configuration behaviour stays testable.
struct ScreenshotShortcut: Equatable, Codable, Hashable {
    /// Virtual key code of the non-modifier key (e.g. 18 for the "1" key).
    let keyCode: Int
    /// Display character for the key, e.g. "1".
    let character: String
    let modifiers: ShortcutModifiers

    init(keyCode: Int, character: String, modifiers: ShortcutModifiers) {
        self.keyCode = keyCode
        self.character = character
        self.modifiers = modifiers
    }

    /// The MVP development default: Cmd+Shift+1 (keyCode 18 is the ANSI "1" key on macOS).
    static let developmentDefault = ScreenshotShortcut(
        keyCode: 18,
        character: "1",
        modifiers: [.command, .shift]
    )

    /// Human-readable form such as "⇧⌘1", suitable for the Preferences recorder.
    var displayString: String {
        modifiers.symbols + character.uppercased()
    }

    /// A shortcut is only usable as a global hotkey when it carries at least one non-shift modifier,
    /// so a bare key (or a shift-only combo) can never be registered and hijack ordinary typing.
    var isValid: Bool {
        guard !character.isEmpty else { return false }
        return modifiers.contains(.command)
            || modifiers.contains(.control)
            || modifiers.contains(.option)
    }
}
