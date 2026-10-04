import AppKit
import Combine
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
    private var keyMonitor: Any?
    private var scrollMonitor: Any?
    private var magnifyMonitor: Any?

    private static let headerHeight: CGFloat = 52
    private static let minContentSize = NSSize(width: 720, height: 480)

    init(captured: CapturedImage, export: EditorExportService,
         rendering: AnyPublisher<RoughStroke.Rendering, Never>) {
        let model = EditorModel(captured: captured, export: export, rendering: rendering)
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
        // The header drags the window via its own `WindowDragArea`; window-wide background dragging is
        // OFF so a press-drag on the canvas reaches the drawing gesture instead of moving the window.
        window.isMovableByWindowBackground = false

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

        // Seed the viewport with the opening canvas size so the first frame already renders at fit
        // (the canvas keeps reporting subsequent layout changes itself).
        model.canvasResized(to: CGSize(width: contentSize.width,
                                       height: contentSize.height - Self.headerHeight))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Bring the editor to the front, activating the app so the freshly captured screenshot is ready
    /// to edit. Opening it flips the Dock icon on via the `Activation` rule.
    func present() {
        installKeyMonitor()
        installTrackpadMonitors()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Keyboard-First Editing

    /// Keyboard-First Editing (CONTEXT.md): V/A/R/T/B switch tool, Delete/Backspace remove the selection,
    /// Cmd+Z / Cmd+Shift+Z drive Edit History, Cmd+C / Cmd+S export, and Escape runs the Editor Escape
    /// Behavior (closing the window only when nothing is active). A local key-down monitor scoped to this
    /// window keeps the shortcuts working without a SwiftUI menu scene; events meant for other windows
    /// pass straight through.
    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.window else { return event }
            return self.handle(event) ? nil : event
        }
    }

    private static let escapeKeyCode: UInt16 = 53

    private func handle(_ event: NSEvent) -> Bool {
        // Escape always runs the Editor Escape Behavior first — even mid-text-edit, where it commits the
        // label — and closes the editor only when nothing is active.
        if event.keyCode == Self.escapeKeyCode {
            if model.escape() == .nothingActive { window?.performClose(nil) }
            return true
        }

        // While an on-canvas label is focused every other key belongs to its field — typing the tool
        // letters, Cmd+C/Cmd+Z for the text, etc. — so let those events pass straight through.
        if model.isEditingText { return false }

        let command = event.modifierFlags.contains(.command)
        let shift = event.modifierFlags.contains(.shift)

        if command {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "z": shift ? model.redo() : model.undo(); return true
            case "c": model.copyImage(); return true
            case "s": model.savePNG(); return true
            // Basic Zoom: Cmd+Plus / Cmd+Minus step, Cmd+0 fits, Cmd+1 is pixel-perfect 100%.
            // "=" is the Plus key without Shift, so both layouts of Cmd+Plus work.
            case "=", "+": model.zoomIn(); return true
            case "-": model.zoomOut(); return true
            case "0": model.zoomToFit(); return true
            case "1": model.zoomToActualSize(); return true
            default: return false
            }
        }

        switch event.keyCode {
        case 51, 117: // Delete (Backspace) and Forward Delete
            model.deleteSelection()
            return true
        case 36, 76: // Return and numpad Enter commit the in-progress Crop frame (ADR 0010).
            guard model.editor.tool == .crop else { return false }
            model.commitCrop()
            return true
        default:
            break
        }

        switch event.charactersIgnoringModifiers?.lowercased() {
        case "v": model.selectTool(.select); return true
        case "c": model.selectTool(.crop); return true
        case "a": model.selectTool(.arrow); return true
        case "l": model.selectTool(.line); return true
        case "r": model.selectTool(.rectangle); return true
        case "e": model.selectTool(.ellipse); return true
        case "p": model.selectTool(.freehand); return true
        case "t": model.selectTool(.text); return true
        case "n": model.selectTool(.number); return true
        case "b": model.selectTool(.redaction); return true
        default: return false
        }
    }

    // MARK: - Trackpad zoom & pan

    /// Basic Zoom's trackpad half: pinch zooms anchored at the pointer, two-finger scroll pans
    /// whenever the image overflows (clamping makes it a no-op otherwise). Local monitors scoped to
    /// this window, like the key monitor — SwiftUI's gestures carry no pinch anchor and the canvas
    /// must not live inside an `NSScrollView`, so the shell forwards raw AppKit events into the pure
    /// viewport instead.
    private func installTrackpadMonitors() {
        guard scrollMonitor == nil else { return }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, event.window === self.window,
                  self.canvasPoint(of: event) != nil else { return event }
            self.model.scroll(by: CGSize(width: event.scrollingDeltaX,
                                         height: event.scrollingDeltaY))
            return nil
        }
        magnifyMonitor = NSEvent.addLocalMonitorForEvents(matching: .magnify) { [weak self] event in
            guard let self, event.window === self.window,
                  let anchor = self.canvasPoint(of: event) else { return event }
            self.model.magnify(by: 1 + event.magnification, anchor: anchor)
            return nil
        }
    }

    /// The event's location in the canvas's top-left-origin point space, or `nil` when the pointer
    /// is outside the canvas (over the header, or outside the window).
    private func canvasPoint(of event: NSEvent) -> CGPoint? {
        guard let contentView = window?.contentView else { return nil }
        let location = contentView.convert(event.locationInWindow, from: nil)
        guard contentView.bounds.contains(location) else { return nil }
        let canvasY = contentView.bounds.height - location.y - Self.headerHeight
        guard canvasY >= 0 else { return nil }
        return CGPoint(x: location.x, y: canvasY)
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
        for monitor in [keyMonitor, scrollMonitor, magnifyMonitor].compactMap({ $0 }) {
            NSEvent.removeMonitor(monitor)
        }
        keyMonitor = nil
        scrollMonitor = nil
        magnifyMonitor = nil
        onWindowClose()
    }
}
