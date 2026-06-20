import AppKit
import os.log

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

    /// Strong reference for the process lifetime. `NSStatusBar` does **not** retain the item;
    /// dropping this reference removes the icon from the menu bar. Created exactly once in
    /// `installStatusItem()`; macOS owns the menu-bar slot and we don't fight it (see that method).
    private var statusItem: NSStatusItem!

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "MenuBar")

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
        installStatusItem()
        observeWindowChanges()
        syncActivationPolicy()
    }

    /// Re-sync the activation policy whenever a window opens (becomes key) or closes, so the Dock
    /// icon follows the pure `Activation` rule live — on while a window is open, off at rest. The
    /// rule ignores non-main windows (e.g. the status item), so menu interactions don't flip it.
    private func observeWindowChanges() {
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.willCloseNotification] {
            center.addObserver(self, selector: #selector(windowVisibilityChanged),
                               name: name, object: nil)
        }
    }

    @objc private func windowVisibilityChanged(_ notification: Notification) {
        syncActivationPolicy()
    }
    
    /// Build the menu-bar camera item and its menu.
    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // Stable (no UUID) autosave name so a slot the user sets with ⌘-drag persists across runs.
        item.autosaveName = "com.znymok.app.mainStatusItem.v2"

        if let button = item.button {
            let image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Znymok")
            image?.isTemplate = true // adapts to dark/light menu bar
            button.image = image
        }

        let menu = NSMenu()
        let takeScreenshotItem = NSMenuItem(title: "Take Screenshot", action: #selector(takeScreenshot), keyEquivalent: "")
        takeScreenshotItem.target = self
        menu.addItem(takeScreenshotItem)

        // Standard macOS 13+ "Settings…" label and ⌘, key equivalent (MVP Menu). The key equivalent
        // fires while a Znymok window is key; the menu item is the always-available path otherwise.
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Znymok", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu

        // We expose no "hide" affordance, so the item should always be visible.
        item.isVisible = true

        statusItem = item
    }

    @objc private func takeScreenshot() {
        coordinator.takeScreenshot()
    }

    @objc private func openSettings() {
        coordinator.openSettings()
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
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
