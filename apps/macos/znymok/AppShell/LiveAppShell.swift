import AppKit
import SwiftUI

/// Production `CaptureStarting`. The Region Capture slice replaces the body with the real
/// overlay-and-selection flow that, on success, calls `AppShell.presentEditor(_:)`.
final class LiveCaptureStarter: CaptureStarting {
    func startCapture() {
        // Region Capture integration point.
    }
}

/// Production `PreferencesOpening`. Opens the MVP Preferences window over a long-lived
/// `PreferencesModel`, so the configured Screenshot Shortcut persists across open/close.
final class LivePreferencesOpener: PreferencesOpening {
    private let model: PreferencesModel
    private var windowController: NSWindowController?

    init(model: PreferencesModel) {
        self.model = model
    }

    func openPreferences() {
        if windowController == nil {
            let hosting = NSHostingController(rootView: PreferencesView(model: model))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Znymok Preferences"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            windowController = NSWindowController(window: window)
        }
        NSApp.activate(ignoringOtherApps: true)
        windowController?.window?.center()
        windowController?.showWindow(nil)
    }
}

/// Production `AppTerminating` backed by the shared application instance.
final class LiveAppTerminator: AppTerminating {
    func terminate() {
        NSApplication.shared.terminate(nil)
    }
}

@MainActor
func makeLiveAppShell() -> AppShell {
    let preferencesModel = PreferencesModel(store: UserDefaultsShortcutStore())
    let checker = LivePermissionChecker()
    return AppShell(
        capture: LiveCaptureStarter(),
        preferences: LivePreferencesOpener(model: preferencesModel),
        termination: LiveAppTerminator(),
        permissions: checker,
        permissionSetup: LivePermissionSetupPresenter(checker: checker)
    )
}
