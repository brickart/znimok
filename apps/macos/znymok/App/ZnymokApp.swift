import AppKit
import SwiftUI

/// Composition root for Znymok's menu-bar utility (ADR 0004).
///
/// Znymok launches as an `LSUIElement` menu-bar app: a `MenuBarExtra` with a camera icon
/// offering **Take Screenshot** and **Quit**, and no Dock icon at rest. The `AppDelegate`
/// owns the `AppCoordinator` (which will wire each feature's `Live` impl into its `Core`
/// protocol) and applies the pure `Activation` rule so the Dock icon appears only while a
/// window is open. Permissions, hotkey, and real capture arrive in later Layer 1 slices.
@main
struct ZnymokApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Znymok", systemImage: "camera.viewfinder") {
            Button("Take Screenshot") {
                appDelegate.coordinator.takeScreenshot()
            }

            Divider()

            Button("Quit Znymok") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
