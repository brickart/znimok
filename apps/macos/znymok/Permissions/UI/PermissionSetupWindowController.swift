import AppKit
import SwiftUI

/// Hosts the SwiftUI `PermissionSetupView` in a real `NSWindow` (ADR 0004 — the impure UI shell).
/// A titled, main-capable window so the pure `Activation` rule flips the Dock icon on while it is
/// open and off when it closes. The view model keeps the rows live (light poll + app-active
/// observer + capture-probe); when it detects the "granted but needs relaunch" state this
/// controller raises Znymok's own Relaunch popup as a sheet on this window — sequential to the
/// system prompt, never on top of it (PRD User Stories 10–11).
@MainActor
final class PermissionSetupWindowController: NSWindowController, NSWindowDelegate {
    private let viewModel: PermissionSetupViewModel

    /// Guards against stacking Relaunch prompts if the probe keeps failing across poll ticks.
    private var isShowingRelaunchPrompt = false

    /// Notifies the owner (the coordinator) when the window closes, so it can release this
    /// controller instead of holding a closed window.
    var onWindowClose: () -> Void = {}

    init(service: PermissionsService) {
        let viewModel = PermissionSetupViewModel(service: service)
        self.viewModel = viewModel

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 640),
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
        // ...and raises Znymok's own Relaunch popup when capture is granted-but-needs-relaunch.
        viewModel.onRelaunchNeeded = { [weak self] in self?.presentRelaunchPrompt() }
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

    /// Znymok's own Relaunch popup for the "granted but needs relaunch" state. Shown as a sheet on
    /// our window — so it appears after the user has finished with System Settings and returned,
    /// never stacked over the macOS permission prompt. Confirming relaunches; "Later" leaves the
    /// setup window open so the user can decide when.
    private func presentRelaunchPrompt() {
        guard let window, !isShowingRelaunchPrompt else { return }
        isShowingRelaunchPrompt = true

        let alert = NSAlert()
        alert.messageText = "Relaunch Znymok to finish"
        alert.informativeText = "Screen Recording is granted, but macOS needs Znymok to relaunch before it can capture your screen."
        alert.addButton(withTitle: "Relaunch Znymok")
        alert.addButton(withTitle: "Later")
        alert.beginSheetModal(for: window) { [weak self] response in
            self?.isShowingRelaunchPrompt = false
            if response == .alertFirstButtonReturn {
                self?.viewModel.relaunch()
            }
        }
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
