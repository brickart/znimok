import Carbon
import Foundation

/// Carbon-backed global hotkey registration for the screenshot shortcut.
///
/// SwiftUI's `.keyboardShortcut` only works while menu commands are active; this registrar installs a
/// real system hotkey so Cmd+Shift+1 reaches the menu bar app from anywhere.
@MainActor
final class CarbonScreenshotShortcutRegistrar: ScreenshotShortcutRegistering {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var action: (@MainActor () -> Void)?

    private let signature: OSType = 0x5A4E594D // "ZNYM"
    private let id: UInt32 = 1

    init() {
        installEventHandler()
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    func register(_ shortcut: ScreenshotShortcut, action: @escaping @MainActor () -> Void) {
        self.action = action
        unregister()

        guard shortcut.isValid else { return }

        let hotKeyID = EventHotKeyID(signature: signature, id: id)
        let status = RegisterEventHotKey(
            UInt32(shortcut.keyCode),
            shortcut.carbonModifierFlags,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status != noErr {
            hotKeyRef = nil
        }
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    private func fire() {
        action?()
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return noErr }
            let eventKind = GetEventKind(event)
            guard eventKind == UInt32(kEventHotKeyPressed) else { return noErr }

            let registrar = Unmanaged<CarbonScreenshotShortcutRegistrar>
                .fromOpaque(userData)
                .takeUnretainedValue()
            Task { @MainActor in
                registrar.fire()
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
    }
}

private extension ScreenshotShortcut {
    var carbonModifierFlags: UInt32 {
        var flags: UInt32 = 0
        if modifiers.contains(.command) { flags |= UInt32(cmdKey) }
        if modifiers.contains(.shift) { flags |= UInt32(shiftKey) }
        if modifiers.contains(.option) { flags |= UInt32(optionKey) }
        if modifiers.contains(.control) { flags |= UInt32(controlKey) }
        return flags
    }
}
