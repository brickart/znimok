import Foundation

/// Pure verdict for a candidate Screenshot Shortcut captured by the Shortcut Recorder (ADR 0004): a
/// hardware key code plus its modifiers in, a `.valid` / `.needsModifier` / `.reserved(name)` result
/// out — no `NSEvent`, so the accept/reject/warn rules are unit-tested without the Settings window.
///
/// Two rules, in order:
/// 1. A shortcut must carry a **qualifying modifier** — Command, Control, or Option. Shift alone does
///    not qualify (Shift+1 is just "!"), so a bare key or bare Shift is `.needsModifier` and the
///    recorder keeps recording with an inline hint. Shift *alongside* a qualifier is fine, so
///    Cmd+Shift+1 is valid.
/// 2. A small hardcoded set of macOS **screenshot/Spaces** combos resolves to `.reserved(name)` —
///    named, **not** rejected (CONTEXT.md "Shortcut Recorder"). The recorder still commits and applies
///    a reserved combo, showing a non-blocking warning; macOS cannot be toggled programmatically.
enum ShortcutValidation {
    enum Result: Equatable {
        /// A qualifying modifier is present and the combo isn't a known macOS one — commit it.
        case valid
        /// No qualifying modifier (bare key, or Shift alone) — keep recording, hint to add ⌘/⌃/⌥.
        case needsModifier
        /// A combo macOS already uses; `name` describes what macOS does with it. Warn, don't block.
        case reserved(name: String)
    }

    /// The qualifying modifiers — at least one must be held for a shortcut to be valid. Shift is
    /// deliberately excluded so it only ever refines another modifier.
    private static let qualifying: ShortcutModifiers = [.command, .control, .option]

    /// Verdict for a candidate combo. Reserved combos are matched *before* the generic `.valid` path
    /// (but only once a qualifying modifier is present, so a bare key is always `.needsModifier`).
    static func validate(keyCode: UInt16, modifiers: ShortcutModifiers) -> Result {
        guard !modifiers.isDisjoint(with: qualifying) else { return .needsModifier }
        if let reserved = reserved.first(where: {
            $0.shortcut.matches(keyCode: keyCode, modifiers: modifiers)
        }) {
            return .reserved(name: reserved.name)
        }
        return .valid
    }

    /// Known macOS combos a recorded shortcut can collide with. Matched on an **exact** modifier set
    /// (via `Shortcut.matches`), so e.g. Cmd+Shift+Control+4 is a different, unclaimed combo. Kept
    /// small and well-known rather than an exhaustive denylist (CONTEXT.md _Avoid_).
    private static let reserved: [(shortcut: Shortcut, name: String)] = [
        // System screenshot family (⌘⇧3–6).
        (Shortcut(keyCode: 0x14, modifiers: [.command, .shift]), "macOS screenshot of the whole screen"),
        (Shortcut(keyCode: 0x15, modifiers: [.command, .shift]), "macOS screenshot of a selected area"),
        (Shortcut(keyCode: 0x17, modifiers: [.command, .shift]), "macOS screenshot and recording options"),
        (Shortcut(keyCode: 0x16, modifiers: [.command, .shift]), "macOS screenshot of the Touch Bar"),
        // Spaces navigation (⌃← / ⌃→).
        (Shortcut(keyCode: 0x7B, modifiers: [.control]), "macOS Spaces: move one space left"),
        (Shortcut(keyCode: 0x7C, modifiers: [.control]), "macOS Spaces: move one space right"),
    ]
}
