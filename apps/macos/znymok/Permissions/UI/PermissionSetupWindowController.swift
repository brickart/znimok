import AppKit
import SwiftUI

/// Hosts the SwiftUI `PermissionSetupView` in a real `NSWindow` (ADR 0004 — the impure UI shell).
/// A titled, main-capable window so the pure `Activation` rule flips the Dock icon on while it is
/// open and off when it closes. When the user returns focus to the window (e.g. back from System
/// Settings) it re-reads grants so the rows and the "Znymok is ready" state reflect what was just
/// granted; the full liveness — light poll, app-active observer, capture-probe, Relaunch popup —
/// is the next slice (#17).
@MainActor
final class PermissionSetupWindowController: NSWindowController, NSWindowDelegate {
    private let viewModel: PermissionSetupViewModel

    /// Notifies the owner (the coordinator) when the window closes, so it can release this
    /// controller instead of holding a closed window.
    var onWindowClose: () -> Void = {}

    init(service: PermissionsService) {
        let viewModel = PermissionSetupViewModel(service: service)
        self.viewModel = viewModel

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 380),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Get Started"
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.contentView = NSHostingView(rootView: PermissionSetupView(viewModel: viewModel))
        window.center()

        super.init(window: window)
        window.delegate = self

        // The view model closes the window via the Done button or the auto-close timer.
        viewModel.onClose = { [weak self] in self?.close() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Bring the setup window to the front, activating the app so it isn't buried behind others.
    func present() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: NSWindowDelegate

    /// Re-read grants whenever the user returns to the window, so granting a permission in System
    /// Settings and clicking back updates the rows (and can reach the "ready" state).
    func windowDidBecomeKey(_ notification: Notification) {
        viewModel.refresh()
    }

    func windowWillClose(_ notification: Notification) {
        onWindowClose()
    }
}
