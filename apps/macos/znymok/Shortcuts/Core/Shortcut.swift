import Foundation

/// A modifier key that can be part of a global shortcut. A pure mirror of the system's event
/// modifier flags so the matcher stays free of any event framework (ADR 0004) and is unit-testable
/// without launching the app. `ShortcutsLive` maps real `CGEventFlags` into this at the seam.
struct ShortcutModifiers: OptionSet, Equatable, Codable {
    let rawValue: Int

    static let command = ShortcutModifiers(rawValue: 1 << 0)
    static let shift = ShortcutModifiers(rawValue: 1 << 1)
    static let option = ShortcutModifiers(rawValue: 1 << 2)
    static let control = ShortcutModifiers(rawValue: 1 << 3)
}

/// A global keyboard shortcut: a key plus the exact set of modifiers that must accompany it. Pure
/// value type so the match decision (`matches(keyCode:modifiers:)`) is unit-tested without any event
/// framework; `ShortcutsLive` feeds it plain values pulled off the real `CGEvent`.
struct Shortcut: Equatable, Codable {
    /// The hardware key code (matches the event's keyboard keycode), independent of layout/modifiers.
    let keyCode: UInt16
    /// The modifiers that must be held — exactly, no more and no less.
    let modifiers: ShortcutModifiers

    /// Whether a key event with the given key code and modifiers matches this shortcut. Modifiers
    /// must match exactly so Cmd+Shift+1 does not also fire when an extra modifier (e.g. Control)
    /// is held.
    func matches(keyCode: UInt16, modifiers: ShortcutModifiers) -> Bool {
        self.keyCode == keyCode && self.modifiers == modifiers
    }
}

extension Shortcut {
    /// The MVP development default global capture shortcut, **Cmd+Shift+1** (CONTEXT.md
    /// "Screenshot Shortcut"). `0x12` is the hardware key code for the top-row "1" key.
    static let captureDefault = Shortcut(keyCode: 0x12, modifiers: [.command, .shift])
}

/// What the app needs from the impure global-hotkey layer, expressed without any event framework so
/// the feature depends only on this `Core` protocol (ADR 0004). `ShortcutsLive` is the real
/// CGEventTap; tests can substitute a stub. Starting delivers `onTrigger` on each match of the
/// configured shortcut.
@MainActor
protocol ShortcutMonitor: AnyObject {
    /// Begin watching for the capture shortcut; `onTrigger` fires once per matching key press.
    func start(onTrigger: @escaping () -> Void)
    /// Rebind the live hotkey to a new combo with no relaunch — used when the Shortcut Recorder
    /// commits a change. Takes effect immediately for an already-started monitor.
    func update(to shortcut: Shortcut)
    /// Stop watching and release the underlying monitor.
    func stop()
}
