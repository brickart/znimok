import AppKit
import SwiftUI

/// Hosts the SwiftUI `SettingsView` in a real `NSWindow` (ADR 0004 — the impure UI shell), reusing
/// the `PermissionSetupWindowController` composition pattern. A small, **non-resizable** titled
/// window (no `.resizable` in the style mask), centered on first open and brought frontmost via
/// `NSApp.activate`. Because it's an ordinary main window, the existing pure `Activation` rule flips
/// the Dock icon on while it's open and off when it closes — no special-casing.
///
/// The coordinator owns a single instance and reuses it while open (`present()` brings it forward),
/// so opening Settings a second time never spawns a duplicate window. `windowDidBecomeKey` re-reads
/// the launch-at-login status so the toggle tracks System Settings → Login Items.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let viewModel: SettingsViewModel

    /// Notifies the owner (the coordinator) when the window closes, so it can release this controller
    /// and let the next open create a freshly centered window.
    var onWindowClose: () -> Void = {}

    init(launchAtLogin: LaunchAtLoginService,
         crashReporting: CrashReportingService,
         autoUpdate: AutoUpdateService,
         cleanStyle: CleanStyleService,
         screenshotShortcut: ScreenshotShortcutService,
         version: AppVersionInfo = AppVersionInfo()) {
        let viewModel = SettingsViewModel(launchAtLogin: launchAtLogin,
                                          crashReporting: crashReporting,
                                          autoUpdate: autoUpdate,
                                          cleanStyle: cleanStyle,
                                          screenshotShortcut: screenshotShortcut,
                                          version: version)
        self.viewModel = viewModel

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 240),
            styleMask: [.titled, .closable],   // no .resizable → fixed-size utility window
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.contentView = NSHostingView(rootView: SettingsView(viewModel: viewModel))
        window.center()

        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Bring the Settings window to the front, activating the app so it isn't buried behind others.
    func present() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: NSWindowDelegate

    /// Re-read the launch-at-login status whenever the window comes forward, so changing it in System
    /// Settings → Login Items doesn't leave a stale toggle.
    func windowDidBecomeKey(_ notification: Notification) {
        viewModel.refreshLaunchAtLogin()
    }

    /// Switching to another app cancels a recording, so the chip never stays on "Press a shortcut…"
    /// behind another app's window.
    func windowDidResignKey(_ notification: Notification) {
        viewModel.focusLost()
    }

    func windowWillClose(_ notification: Notification) {
        // Tear down the recording monitor if the window closes mid-recording, so no local NSEvent
        // monitor outlives the window.
        viewModel.cancelRecording()
        onWindowClose()
    }
}
