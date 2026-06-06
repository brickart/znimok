import Combine

/// Starts Region Capture. The MVP shell only knows how to *route* a capture request here;
/// the Region Capture slice provides the real overlay-and-selection implementation.
protocol CaptureStarting: AnyObject {
    func startCapture()
}

/// Opens the Preferences surface. The shortcut-configuration slice provides the real window.
protocol PreferencesOpening: AnyObject {
    func openPreferences()
}

/// Terminates the application. Backed by `NSApplication` in production; faked in tests.
protocol AppTerminating: AnyObject {
    func terminate()
}

/// Opens the focused Permission Setup window. The Permission Setup slice provides the real window;
/// faked in tests.
@MainActor
protocol PermissionSetupPresenting: AnyObject {
    func presentPermissionSetup()
}

/// The app-level coordination point for the Menu Bar Utility.
///
/// `AppShell` owns the MVP Menu actions (Take Screenshot, Preferences, Quit Znymok) and the lifecycle
/// of the single Temporary Editor session. It has no AppKit/SwiftUI dependency so the shell's
/// behaviour is unit-testable in isolation; the live AppKit wiring lives in `LiveAppShell`.
@MainActor
final class AppShell: ObservableObject {
    /// The single active Temporary Editor session, or `nil` when no screenshot is being prepared.
    @Published private(set) var activeEditor: EditorSession?

    private let capture: CaptureStarting
    private let preferences: PreferencesOpening
    private let termination: AppTerminating
    private let permissions: PermissionChecking
    private let permissionSetup: PermissionSetupPresenting

    init(
        capture: CaptureStarting,
        preferences: PreferencesOpening,
        termination: AppTerminating,
        permissions: PermissionChecking,
        permissionSetup: PermissionSetupPresenting
    ) {
        self.capture = capture
        self.preferences = preferences
        self.termination = termination
        self.permissions = permissions
        self.permissionSetup = permissionSetup
    }

    /// Routes a "Take Screenshot" request into the Capture-to-Editor Flow.
    ///
    /// Capture is gated on the required macOS permissions: if any is missing, this opens Permission
    /// Setup instead of starting Region Capture, so a blocked capture is explained rather than failing
    /// silently. A later request while permissions are still missing simply opens Permission Setup again.
    func takeScreenshot() {
        guard requiredPermissionsGranted else {
            permissionSetup.presentPermissionSetup()
            return
        }
        capture.startCapture()
    }

    private var requiredPermissionsGranted: Bool {
        PermissionKind.allCases.allSatisfy { permissions.status(of: $0) == .granted }
    }

    /// Routes a "Preferences" request to the preferences surface.
    func openPreferences() {
        preferences.openPreferences()
    }

    /// Terminates Znymok cleanly.
    func quit() {
        termination.terminate()
    }

    /// Presents a freshly captured screenshot in the Temporary Editor. Any existing session is
    /// replaced so that at most one editor is ever active.
    func presentEditor(_ session: EditorSession) {
        activeEditor = session
    }

    /// Discards the current Temporary Editor session immediately, without an unsaved-changes prompt.
    func closeEditor() {
        activeEditor = nil
    }
}
