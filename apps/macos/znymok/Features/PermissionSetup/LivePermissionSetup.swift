import AppKit
import ApplicationServices
import CoreGraphics
import SwiftUI

/// Production `PermissionChecking`.
///
/// Both checks are synchronous snapshots that never trigger a system prompt: `AXIsProcessTrusted()`
/// for Accessibility and `CGPreflightScreenCaptureAccess()` for Screen Recording. Both reflect live
/// TCC state, so a grant made in System Settings is picked up the next time the presenter refreshes
/// (on app activation / window focus).
@MainActor
final class LivePermissionChecker: PermissionChecking {
    func status(of kind: PermissionKind) -> PermissionStatus {
        switch kind {
        case .accessibility:
            return AXIsProcessTrusted() ? .granted : .missing
        case .screenRecording:
            return CGPreflightScreenCaptureAccess() ? .granted : .missing
        }
    }
}

final class LivePermissionSettingsOpener: PermissionSettingsOpening {
    func openSettings(for kind: PermissionKind) {
        guard let url = kind.systemSettingsURL else { return }
        NSWorkspace.shared.open(url)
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
    private static let contentSize = NSSize(width: 480, height: 520)

    private let checker: PermissionChecking
    private let settingsOpener: PermissionSettingsOpening
    private var window: NSWindow?
    private var model: PermissionSetupModel?
    private var keyObserver: NSObjectProtocol?
    private var appActivationObserver: NSObjectProtocol?
    private var refreshTimer: Timer?

    init(
        checker: PermissionChecking,
        settingsOpener: PermissionSettingsOpening = LivePermissionSettingsOpener()
    ) {
        self.checker = checker
        self.settingsOpener = settingsOpener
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
            settingsOpener: settingsOpener,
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

        // Re-check whenever any app is activated — in particular when the user switches back from
        // System Settings after toggling a permission. This is the workspace notification center, the
        // signal the previous shipping build relied on, and it fires even with the window left non-key
        // (e.g. Settings and Permission Setup side by side).
        appActivationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak model] _ in
            Task { @MainActor in model?.refresh() }
        }

        self.model = model
        self.window = window
        startRefreshTimer()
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
        if let appActivationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(appActivationObserver)
        }
        keyObserver = nil
        appActivationObserver = nil
        refreshTimer?.invalidate()
        refreshTimer = nil
        window?.close()
        window = nil
        model = nil
    }

    private func startRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.model?.refresh() }
        }
    }
}
