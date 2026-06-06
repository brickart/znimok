import AppKit

/// App-lifecycle shell for Znymok's menu-bar behavior (ADR 0004 — the impure side that
/// `Activation` keeps out of its pure rule).
///
/// Owns the `AppCoordinator` composition root and keeps the activation policy in sync with
/// the number of open Znymok windows: `.accessory` (no Dock icon) at rest, `.regular` (Dock
/// icon) while any window is open. Window bookkeeping lives here; the decision lives in the
/// pure `Activation` rule. Which windows "count" is decided by `activationPolicy(for:)`, kept
/// `static` so it can be unit-tested against real `NSWindow`s without launching the app.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()
    private var observers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
        observeWindowChanges()
        syncActivationPolicy()
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    /// Activation policy for a given set of app windows. An ordinary on-screen window (one that
    /// is visible and can become main) means a Dock icon; the `MenuBarExtra` status item and
    /// other non-main panels don't count. Pure given its input, so it's unit-tested directly.
    static func activationPolicy(for windows: [NSWindow]) -> NSApplication.ActivationPolicy {
        let count = windows.filter { $0.isVisible && $0.canBecomeMain }.count
        return Activation.policy(forOpenWindowCount: count)
    }

    /// Re-sync the activation policy whenever a window opens or closes.
    private func observeWindowChanges() {
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            NSWindow.didBecomeKeyNotification,
            NSWindow.willCloseNotification,
        ]
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.syncActivationPolicy()
            }
        }
    }

    /// Apply the activation policy for the app's current windows.
    private func syncActivationPolicy() {
        // Defer to the next runloop tick so a window that's closing has already left
        // `NSApp.windows` before we count.
        DispatchQueue.main.async {
            let policy = AppDelegate.activationPolicy(for: NSApp.windows)
            if NSApp.activationPolicy() != policy {
                NSApp.setActivationPolicy(policy)
            }
        }
    }
}
