import AppKit
import SwiftUI

/// Empty menu-bar skeleton for the layered rebuild.
///
/// This is Phase 0: the app launches as a menu-bar utility (`LSUIElement`) with a
/// single Quit item and no window. Permissions, capture, and the editor arrive in
/// the feature layers — see `docs/adr/` and the per-layer PRDs.
@main
struct ZnymokApp: App {
    var body: some Scene {
        MenuBarExtra("Znymok", systemImage: "camera.viewfinder") {
            Button("Quit Znymok") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
