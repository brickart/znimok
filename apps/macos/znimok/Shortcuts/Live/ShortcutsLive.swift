import CoreGraphics
import Foundation
import os.log

/// The impure global-hotkey shell (ADR 0004): a **CGEventTap** (Quartz Event Services — pure-Swift,
/// not Carbon `RegisterEventHotKey`, per ADR 0005) that watches every key-down session-wide and
/// fires the trigger when one matches the configured `Shortcut`. A `.defaultTap` lets us **consume**
/// the matched key (return `nil`) so the focused app never sees it — unlike `NSEvent`'s observe-only
/// `addGlobalMonitorForEvents`, which leaked Cmd+Shift+1 through to whatever app was frontmost (e.g.
/// Xcode also acting on it). Session-wide key capture requires the Accessibility permission (ADR
/// 0005); until that is granted `tapCreate` returns `nil`, which is why the Take Screenshot menu
/// item is the always-available fallback trigger. Verified by hand-running.
@MainActor
final class ShortcutsLive: ShortcutMonitor {
    private var shortcut: Shortcut
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var onTrigger: (() -> Void)?
    /// True while the Shortcut Recorder is recording: the tap is disabled and, should it be re-enabled
    /// (a rebind or the system turning it back on), a match still passes through untouched.
    private var isSuspended = false

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znimok.app",
                             category: "Shortcuts")

    init(shortcut: Shortcut = .captureDefault) {
        self.shortcut = shortcut
    }

    func start(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger

        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,                 // .defaultTap (not .listenOnly) can consume events
            eventsOfInterest: mask,
            callback: Self.eventCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            // Accessibility not granted yet — the tap can't be created. The menu item still works.
            log.error("Could not create event tap (Accessibility missing?) — hotkey disabled, menu trigger still works")
            return
        }
        eventTap = tap

        // The tap fires on whichever run loop owns its source. `start()` runs on the main actor, so
        // this is the main run loop (the AppKit `app.run()` loop) and the callback is effectively
        // main-isolated (see `MainActor.assumeIsolated` below).
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: !isSuspended)
    }

    /// Turn the hotkey off while the Shortcut Recorder listens, so the current combo reaches the
    /// recorder instead of starting a capture. A no-op when the tap was never created.
    func suspend() {
        guard let eventTap else { return }
        isSuspended = true
        CGEvent.tapEnable(tap: eventTap, enable: false)
    }

    /// Turn a suspended hotkey back on. A no-op when the tap was never created.
    func resume() {
        guard let eventTap else { return }
        isSuspended = false
        CGEvent.tapEnable(tap: eventTap, enable: true)
    }

    /// Rebind the running hotkey to a new combo, live (PRD: no relaunch, no Apply button). Tears the
    /// `CGEventTap` down and recreates it bound to the new `shortcut`, preserving the existing trigger.
    /// If the monitor isn't running yet (e.g. Accessibility not granted, so the tap was never created),
    /// only the stored combo is updated — the next `start()` picks it up.
    func update(to shortcut: Shortcut) {
        self.shortcut = shortcut
        guard eventTap != nil, let trigger = onTrigger else { return }
        stop()
        start(onTrigger: trigger)
    }

    func stop() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        if let tap = eventTap { CFMachPortInvalidate(tap) }
        eventTap = nil
        runLoopSource = nil
        onTrigger = nil
    }

    /// Non-capturing C callback bridged to the instance. The tap runs on the main run loop, so it is
    /// safe to assume main-actor isolation and read the instance's state synchronously.
    private static let eventCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else { return Unmanaged.passUnretained(event) }
        let monitor = Unmanaged<ShortcutsLive>.fromOpaque(userInfo).takeUnretainedValue()
        return MainActor.assumeIsolated {
            monitor.handle(type: type, event: event)
        }
    }

    /// Decide what happens to one tapped event: re-enable a system-disabled tap, consume our exact
    /// hotkey, or pass everything else straight through so other keystrokes still reach apps.
    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // macOS disables a tap that's too slow or after certain user input — turn it back on.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap, !isSuspended { CGEvent.tapEnable(tap: eventTap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown, !isSuspended else { return Unmanaged.passUnretained(event) }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let modifiers = ShortcutModifiers(rawFlags: event.flags.rawValue)
        guard shortcut.matches(keyCode: keyCode, modifiers: modifiers) else {
            return Unmanaged.passUnretained(event)   // not our hotkey — let the focused app have it
        }

        // Our hotkey: fire the trigger and swallow the event so the frontmost app never reacts to it.
        let trigger = onTrigger
        DispatchQueue.main.async { trigger?() }
        return nil
    }
}
