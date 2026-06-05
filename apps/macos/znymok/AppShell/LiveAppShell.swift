import AppKit
import SwiftUI

/// Production CaptureStarting. Uses a CaptureOverlayWindow on the display containing the mouse
/// cursor, captures the selected region via ScreenshotService, and reports success via
/// onCaptureSuccess so AppShell can open the Temporary Editor.
final class LiveCaptureStarter: @MainActor CaptureStarting {
    var onCaptureSuccess: ((EditorSession) -> Void)?
    private var overlayWindow: CaptureOverlayWindow?
    private let screenshotService = ScreenshotService()

    @MainActor func startCapture() {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) })
                     ?? NSScreen.main
                     ?? NSScreen.screens[0]

        let overlay = CaptureOverlayWindow(
            screen: screen,
            onSuccess: { [weak self] region in
                guard let self else { return }
                // Small delay so the overlay fully dismisses before CGWindowListCreateImage reads
                // the display. Without it, the overlay itself may appear in the captured image.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    guard let cgImage = self.screenshotService.captureRegion(region, on: screen) else { return }
                    let image = NSImage(cgImage: cgImage, size: .zero)
                    self.onCaptureSuccess?(EditorSession(image: image))
                }
            },
            onCancel: { /* cancelled or too-small — existing editor unchanged */ }
        )
        overlayWindow = overlay
        overlay.makeKeyAndOrderFront(nil)
    }
}

/// Production `PreferencesOpening`. Opens the MVP Preferences window over a long-lived
/// `PreferencesModel`, so the configured Screenshot Shortcut persists across open/close.
final class LivePreferencesOpener: PreferencesOpening {
    private let model: PreferencesModel
    private var windowController: NSWindowController?

    init(model: PreferencesModel) {
        self.model = model
    }

    func openPreferences() {
        if windowController == nil {
            let hosting = NSHostingController(rootView: PreferencesView(model: model))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Znymok Preferences"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            windowController = NSWindowController(window: window)
        }
        NSApp.activate(ignoringOtherApps: true)
        windowController?.window?.center()
        windowController?.showWindow(nil)
    }
}

/// Production AppTerminating backed by the shared application instance.
final class LiveAppTerminator: AppTerminating {
    func terminate() {
        NSApplication.shared.terminate(nil)
    }
}

@MainActor
func makeLiveAppShell() -> AppShell {
    let preferencesModel = PreferencesModel(store: UserDefaultsShortcutStore())
    let checker = LivePermissionChecker()
    let capture = LiveCaptureStarter()
    let shell = AppShell(
        capture: capture,
        preferences: LivePreferencesOpener(model: preferencesModel),
        termination: LiveAppTerminator(),
        permissions: checker,
        permissionSetup: LivePermissionSetupPresenter(checker: checker)
    )
    capture.onCaptureSuccess = { [weak shell] session in
        shell?.presentEditor(session)
    }
    return shell
}
