import AppKit
import SwiftUI

/// Hosts the Temporary Editor in a real `NSWindow` (ADR 0004 — the impure UI shell). This replaces the
/// throwaway `CapturePreviewWindowController` as the post-capture window: centered on the active
/// display, opened at the capture's fit-scale, with a useful ~720×480 minimum and a maximum relative
/// to the display, and a single-row header that *is* the title bar.
///
/// Title-bar hosting follows the prototype verdict (PRD #32, each detail learned the hard way):
/// `.fullSizeContentView` + transparent/hidden native title bar so the header reaches the top edge;
/// the native traffic-light buttons hidden and redrawn centered in the 52pt bar; and crucially
/// `hostingView.safeAreaRegions = []` so the title-bar safe-area inset doesn't push the header down.
@MainActor
final class TemporaryEditorWindowController: NSWindowController, NSWindowDelegate {
    /// Notifies the coordinator when the window closes so it releases this controller. Editor Close
    /// discards the session immediately — there is no unsaved-changes prompt (CONTEXT.md).
    var onWindowClose: () -> Void = {}

    private let model: EditorModel

    private static let headerHeight: CGFloat = 52
    private static let minContentSize = NSSize(width: 720, height: 480)

    init(captured: CapturedImage, export: EditorExportService) {
        let model = EditorModel(captured: captured, export: export)
        self.model = model

        let screen = Self.activeScreen()
        let contentSize = Self.initialContentSize(for: captured, on: screen)

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = "Znymok"
        window.isMovableByWindowBackground = true

        // The header draws its own traffic lights centered on the tall bar; hide AppKit's, which are
        // pinned to the top ~28pt strip and would float too high.
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true

        window.contentMinSize = Self.minContentSize
        window.contentMaxSize = Self.maxContentSize(on: screen)

        let hostingView = NSHostingView(rootView: TemporaryEditorView(model: model))
        // Without this the title-bar safe-area inset pushes the whole header down ("big top padding").
        hostingView.safeAreaRegions = []
        window.contentView = hostingView

        super.init(window: window)
        window.delegate = self

        // Wire the custom traffic lights to the real window actions.
        model.onClose = { [weak window] in window?.performClose(nil) }
        model.onMiniaturize = { [weak window] in window?.miniaturize(nil) }
        model.onZoom = { [weak window] in window?.zoom(nil) }

        positionCentered(on: screen, size: contentSize)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Bring the editor to the front, activating the app so the freshly captured screenshot is ready
    /// to edit. Opening it flips the Dock icon on via the `Activation` rule.
    func present() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Sizing

    private func positionCentered(on screen: NSScreen, size: NSSize) {
        guard let window else { return }
        let visible = screen.visibleFrame
        let origin = NSPoint(x: visible.midX - size.width / 2,
                             y: visible.midY - size.height / 2)
        window.setFrame(NSRect(origin: origin, size: size), display: false)
    }

    /// The window's opening content size: the screenshot at its fit-scale plus the header, clamped up
    /// to the ~720×480 minimum so tiny captures still get a usable workspace.
    private static func initialContentSize(for captured: CapturedImage, on screen: NSScreen) -> NSSize {
        let pixelSize = CGSize(width: CGFloat(captured.cgImage.width),
                               height: CGFloat(captured.cgImage.height))
        let maxCanvas = maxContentSize(on: screen)
        let availableCanvas = CGSize(width: maxCanvas.width,
                                     height: maxCanvas.height - headerHeight)
        let canvas = CanvasTransform.fitting(imagePixelSize: pixelSize,
                                             displayScale: captured.metrics.scale,
                                             availablePointSize: availableCanvas).canvasPointSize
        return NSSize(width: max(canvas.width.rounded(), minContentSize.width),
                      height: max((canvas.height + headerHeight).rounded(), minContentSize.height))
    }

    /// The maximum content size: most of the active display's visible area, so the editor never opens
    /// or resizes larger than the screen.
    private static func maxContentSize(on screen: NSScreen) -> NSSize {
        let visible = screen.visibleFrame.size
        return NSSize(width: (visible.width * 0.92).rounded(),
                      height: (visible.height * 0.92).rounded())
    }

    private static func activeScreen() -> NSScreen {
        NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens[0]
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        onWindowClose()
    }
}
