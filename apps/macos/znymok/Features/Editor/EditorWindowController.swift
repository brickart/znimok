import AppKit
import SwiftUI

/// NSWindowController that owns the single Temporary Editor window.
///
/// Responsibilities (PRD user stories #24–#30):
/// - Creates an NSPanel with min 720×480 pt and max 92% of the active display.
/// - Centers the window on the display that contains the mouse cursor.
/// - Returns true from windowShouldClose so the editor dismisses immediately
///   without an unsaved-changes prompt (PRD decision #30).
@MainActor
final class EditorWindowController: NSWindowController, NSWindowDelegate {

    /// The enforced minimum window size.
    static let minimumSize = NSSize(width: 720, height: 480)
    private static let maxFraction: CGFloat = 0.92

    init(session: EditorSession) {
        let size = EditorWindowController.initialWindowSize(for: session)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.minSize = EditorWindowController.minimumSize
        panel.maxSize = EditorWindowController.maximumWindowSize()
        panel.contentViewController = NSHostingController(rootView: EditorView(session: session))
        super.init(window: panel)
        panel.delegate = self
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Positions the window centred on the display that contains the mouse cursor.
    func centerOnActiveDisplay() {
        guard let window else { return }
        let screen = EditorWindowController.activeScreen()
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let origin = NSPoint(
            x: frame.midX - window.frame.width  / 2,
            y: frame.midY - window.frame.height / 2
        )
        window.setFrameOrigin(origin)
    }

    // MARK: NSWindowDelegate

    func windowShouldClose(_ sender: NSWindow) -> Bool { true }

    // MARK: Private helpers

    private static func initialWindowSize(for session: EditorSession) -> NSSize {
        let maxSize = maximumWindowSize()
        guard let img = session.image else {
            return NSSize(width: 900, height: 600)
        }
        let sz = img.size
        // Header adds ~44 pt vertically; canvas padding adds ~40 pt on each axis.
        let w = min(max(sz.width  + 40,  minimumSize.width),  maxSize.width)
        let h = min(max(sz.height + 84,  minimumSize.height), maxSize.height)
        return NSSize(width: w, height: h)
    }

    private static func maximumWindowSize() -> NSSize {
        let frame = activeScreen()?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSSize(width: frame.width * maxFraction, height: frame.height * maxFraction)
    }

    private static func activeScreen() -> NSScreen? {
        let pt = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(pt, $0.frame, false) } ?? NSScreen.main
    }
}
