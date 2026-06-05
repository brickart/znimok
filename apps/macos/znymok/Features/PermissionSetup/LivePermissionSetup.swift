import AppKit
import ApplicationServices
import CoreGraphics
import SwiftUI

/// Production `PermissionChecking` backed by macOS permission preflight APIs.
///
/// Both checks are synchronous snapshots, so the capture gate can decide immediately whether to start
/// Region Capture or open Permission Setup.
final class LivePermissionChecker: PermissionChecking {
    func status(of kind: PermissionKind) -> PermissionStatus {
        switch kind {
        case .screenRecording:
            return CGPreflightScreenCaptureAccess() ? .granted : .missing
        case .accessibility:
            return AXIsProcessTrusted() ? .granted : .missing
        }
    }
}

/// Production `PermissionSetupPresenting` that hosts `PermissionSetupView` in a focused utility window.
///
/// Closing the window leaves Znymok running in the menu bar — the presenter never terminates the app.
/// A single window instance is reused, so a repeated capture attempt re-focuses the existing window
/// and re-checks permissions rather than stacking duplicates. While the window is key it refreshes on
/// focus, so permissions granted in System Settings flip it into the completed state.
@MainActor
final class LivePermissionSetupPresenter: PermissionSetupPresenting {
    private static let contentSize = NSSize(width: 420, height: 420)

    private let checker: PermissionChecking
    private var window: NSWindow?
    private var model: PermissionSetupModel?
    private var keyObserver: NSObjectProtocol?

    init(checker: PermissionChecking) {
        self.checker = checker
    }

    func presentPermissionSetup() {
        if let window {
            focus(window)
            model?.refresh()
            return
        }

        let model = PermissionSetupModel(
            checker: checker,
            scheduler: DispatchCompletionScheduler(),
            onClose: { [weak self] in self?.close() }
        )
        let controller = NSHostingController(rootView: PermissionSetupView(model: model))
        controller.sizingOptions = []
        let window = NSWindow(contentViewController: controller)
        window.title = "Permission Setup"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(Self.contentSize)
        window.center()

        keyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: window,
            queue: .main
        ) { [weak model] _ in
            Task { @MainActor in model?.refresh() }
        }

        self.model = model
        self.window = window
        focus(window)
    }

    private func focus(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func close() {
        if let keyObserver {
            NotificationCenter.default.removeObserver(keyObserver)
        }
        keyObserver = nil
        window?.close()
        window = nil
        model = nil
    }
}
