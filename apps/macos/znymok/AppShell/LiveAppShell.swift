import AppKit

/// Production `CaptureStarting`. The Region Capture slice replaces the body with the real
/// overlay-and-selection flow that, on success, calls `AppShell.presentEditor(_:)`.
final class LiveCaptureStarter: CaptureStarting {
    func startCapture() {
        // Region Capture integration point.
    }
}

/// Production `PreferencesOpening`. The shortcut-configuration slice replaces the body with the
/// real MVP Preferences window.
final class LivePreferencesOpener: PreferencesOpening {
    func openPreferences() {
        // Preferences integration point.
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
    let checker = LivePermissionChecker()
    return AppShell(
        capture: LiveCaptureStarter(),
        preferences: LivePreferencesOpener(),
        termination: LiveAppTerminator(),
        permissions: checker,
        permissionSetup: LivePermissionSetupPresenter(checker: checker)
    )
}
