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

    init(capture: CaptureStarting, preferences: PreferencesOpening, termination: AppTerminating) {
        self.capture = capture
        self.preferences = preferences
        self.termination = termination
    }

    /// Routes a "Take Screenshot" request into the Capture-to-Editor Flow.
    func takeScreenshot() {
        capture.startCapture()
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
