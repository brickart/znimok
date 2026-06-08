import AppKit
import SwiftUI

/// Hosts the SwiftUI `CapturePreviewView` in a real `NSWindow` (ADR 0004 — the impure UI shell). A
/// titled, main-capable window so the pure `Activation` rule flips the Dock icon on while it is open
/// and off when it closes. Throwaway Layer 1 scaffolding (CONTEXT.md "Capture Preview"); the
/// Temporary Editor replaces it in Layer 3, so its visuals stay deliberately minimal.
@MainActor
final class CapturePreviewWindowController: NSWindowController, NSWindowDelegate {
    /// Notifies the owner (the coordinator) when the window closes, so it can release this controller
    /// instead of holding a closed window.
    var onWindowClose: () -> Void = {}

    init(captured: CapturedImage) {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.contentSize(for: captured)),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Capture Preview"
        window.contentView = NSHostingView(rootView: CapturePreviewView(captured: captured))
        window.center()

        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Bring the preview to the front, activating the app so the throwaway window isn't buried.
    func present() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    /// The window's content size: the image at its point size (pixels ÷ scale), shrunk to fit within
    /// 80% of the active screen's visible area so a full-display capture doesn't open larger than the
    /// screen. Aspect ratio is preserved.
    private static func contentSize(for captured: CapturedImage) -> NSSize {
        let scale = max(captured.metrics.scale, 1)
        let pointSize = NSSize(width: CGFloat(captured.cgImage.width) / scale,
                               height: CGFloat(captured.cgImage.height) / scale)

        let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.size
            ?? NSSize(width: 1440, height: 900)
        let maxSize = NSSize(width: visible.width * 0.8, height: visible.height * 0.8)

        let fit = min(maxSize.width / pointSize.width, maxSize.height / pointSize.height, 1)
        return NSSize(width: (pointSize.width * fit).rounded(),
                      height: (pointSize.height * fit).rounded())
    }

    // MARK: NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        onWindowClose()
    }
}
