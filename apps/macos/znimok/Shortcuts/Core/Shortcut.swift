import Foundation

/// A modifier key that can be part of a global shortcut. A pure mirror of the system's event
/// modifier flags so the matcher stays free of any event framework (ADR 0004) and is unit-testable
/// without launching the app. Both event seams map their raw flags in through `init(rawFlags:)`.
struct ShortcutModifiers: OptionSet, Equatable, Codable {
    let rawValue: Int

    static let command = ShortcutModifiers(rawValue: 1 << 0)
    static let shift = ShortcutModifiers(rawValue: 1 << 1)
    static let option = ShortcutModifiers(rawValue: 1 << 2)
    static let control = ShortcutModifiers(rawValue: 1 << 3)
}

extension ShortcutModifiers {
    /// The one conversion from the system's raw modifier flags. `NSEvent.ModifierFlags` (the Shortcut
    /// Recorder's local monitor) and `CGEventFlags` (the `ShortcutsLive` event tap) share the same
    /// device-independent bits for ⌘⇧⌥⌃, so both seams pass their `rawValue` here and `Core` stays free
    /// of AppKit and CoreGraphics (ADR 0004). Only those four bits are read: Caps Lock (`1 << 16`),
    /// the numeric-pad flag (`1 << 21`), Fn (`1 << 23`) and the device-dependent low bits are dropped,
    /// so they never reach a recorded combo or break an exact hotkey match.
    init(rawFlags: UInt64) {
        let bits: [(flag: UInt64, modifier: ShortcutModifiers)] = [
            (RawFlag.command, .command),
            (RawFlag.shift, .shift),
            (RawFlag.option, .option),
            (RawFlag.control, .control),
        ]
        var result: ShortcutModifiers = []
        for (flag, modifier) in bits where rawFlags & flag != 0 { result.insert(modifier) }
        self = result
    }

    /// The device-independent modifier bits shared by `NSEvent.ModifierFlags` and `CGEventFlags`.
    private enum RawFlag {
        static let shift: UInt64 = 1 << 17      // NSEvent.ModifierFlags.shift / .maskShift
        static let control: UInt64 = 1 << 18    // .control / .maskControl
        static let option: UInt64 = 1 << 19     // .option / .maskAlternate
        static let command: UInt64 = 1 << 20    // .command / .maskCommand
    }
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
    /// The MVP development default global capture shortcut, **Cmd+Shift+1** (ADR 0018).
    /// `0x12` is the hardware key code for the top-row "1" key.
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
    /// Turn the hotkey off without releasing the monitor, while the Shortcut Recorder listens. A
    /// no-op for a monitor that never started.
    func suspend()
    /// Turn a suspended hotkey back on. A no-op for a monitor that never started.
    func resume()
    /// Stop watching and release the underlying monitor.
    func stop()
}
