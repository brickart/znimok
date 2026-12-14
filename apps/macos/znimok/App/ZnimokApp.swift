import AppKit

/// Process entry point for Znimok's menu-bar utility (ADR 0004).
///
/// Pure AppKit (`NSApplication` + `AppDelegate`) rather than a SwiftUI `App` whose only scene is
/// `MenuBarExtra`. Znimok is an `LSUIElement` agent app with no window at rest; its always-present
/// UI is an `NSStatusItem` owned by `AppDelegate`. On this project's macOS a SwiftUI `MenuBarExtra`
/// is unusable for two reproducible reasons (verified with `log stream`): the moment Control Center
/// sends `NSStatusItemChangeVisibilityAction` at launch, AppKit calls `terminate:` and the app
/// self-exits (clean, no crash report); and even when that termination is blocked, the item stays
/// hidden because macOS persists `"NSStatusItem VisibleCC Item-0" = 0` and `MenuBarExtra` exposes no
/// way to force it visible. An AppKit `NSStatusItem` couples nothing to the app's lifetime and lets
/// us set `isVisible = true` directly. See [[project-menubarextra-self-terminates]].
///
/// `.accessory` keeps the app out of the Dock at launch; `AppDelegate` flips to `.regular` via the
/// pure `Activation` rule while a window is open. SwiftUI still renders view content later (hosted
/// in `NSWindow`s); it just doesn't own the app lifecycle.
@main
@MainActor
enum ZnimokApp {
    /// Retains the delegate for the process lifetime (`NSApplication.delegate` is weak).
    static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
