import AppKit
import os.log

/// The impure global-hotkey shell (ADR 0004): a native `NSEvent` global monitor (not Carbon
/// `RegisterEventHotKey`, per ADR 0005) that watches every key-down system-wide and fires the
/// trigger when one matches the configured `Shortcut`. Global keyboard monitoring requires the
/// Accessibility permission (ADR 0005); until that is granted macOS delivers no events here, which
/// is why the Take Screenshot menu item is the always-available fallback trigger. Verified by
/// hand-running.
@MainActor
final class ShortcutsLive: ShortcutMonitor {
    private let shortcut: Shortcut
    private var monitor: Any?
    private var onTrigger: (() -> Void)?

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "Shortcuts")

    init(shortcut: Shortcut = .captureDefault) {
        self.shortcut = shortcut
    }

    func start(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
        // A global monitor fires only while another app is frontmost — exactly right for a
        // menu-bar utility with no key window of its own.
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event)
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        onTrigger = nil
    }

    private func handle(_ event: NSEvent) {
        guard shortcut.matches(keyCode: event.keyCode,
                               modifiers: ShortcutModifiers(event.modifierFlags)) else { return }
        onTrigger?()
    }
}

private extension ShortcutModifiers {
    /// Map AppKit's modifier flags to the pure `Core` set, keeping only the four modifiers a
    /// shortcut can use so incidental flags (Caps Lock, Fn, numeric pad) never break an exact
    /// match. Lives in `Live/` because it touches `NSEvent` — `Core` stays AppKit-free (ADR 0004).
    init(_ flags: NSEvent.ModifierFlags) {
        var result: ShortcutModifiers = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.control) { result.insert(.control) }
        self = result
    }
}
