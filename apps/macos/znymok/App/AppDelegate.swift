import AppKit

/// App-lifecycle shell for Znymok's menu-bar behavior (ADR 0004 — the impure side that
/// `Activation` keeps out of its pure rule).
///
/// Owns the `AppCoordinator` composition root, the menu-bar `NSStatusItem` (the camera icon
/// with **Take Screenshot** / **Quit**), and keeps the activation policy in sync with the
/// number of open Znymok windows: `.accessory` (no Dock icon) at rest, `.regular` (Dock icon)
/// while any window is open. The status item is AppKit rather than SwiftUI `MenuBarExtra`
/// because, on this project's macOS, a `MenuBarExtra` self-terminates the app when Control
/// Center reshuffles the menu bar at launch and otherwise leaves the item invisible (see
/// `ZnymokApp` for the full rationale). Window bookkeeping lives here; the decision — including
/// which windows "count" — lives in the pure `Activation` rule (`Activation.policy(forWindows:)`),
/// unit-tested without launching the app.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()
    private var statusItem: NSStatusItem?
    private var observers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
        installStatusItem()
        observeWindowChanges()
        syncActivationPolicy()
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    /// Build the menu-bar camera item and its menu.
    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "camera.viewfinder",
                                     accessibilityDescription: "Znymok")
        // Force visibility: macOS persists per-bundle-id status-item visibility under
        // `"NSStatusItem VisibleCC Item-0"`, and a build that showed-then-vanished its item
        // (e.g. the old MenuBarExtra that self-terminated) leaves a `0` there, which silently
        // hides the item on every later launch. We have no "hide" affordance yet, so the item
        // is always visible.
        item.isVisible = true

        let menu = NSMenu()
        menu.addItem(withTitle: "Take Screenshot", action: #selector(takeScreenshot), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Znymok", action: #selector(quit), keyEquivalent: "q")
        menu.items.forEach { $0.target = self }
        item.menu = menu

        statusItem = item
    }

    @objc private func takeScreenshot() {
        coordinator.takeScreenshot()
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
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
        // Defer to the next run-loop tick so a window that's closing has already left
        // `NSApp.windows` before we count.
        DispatchQueue.main.async {
            let policy = Activation.policy(forWindows: NSApp.windows)
            if NSApp.activationPolicy() != policy {
                NSApp.setActivationPolicy(policy)
            }
        }
    }
}
