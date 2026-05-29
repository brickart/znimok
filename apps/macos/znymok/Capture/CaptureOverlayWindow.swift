import AppKit

/// Full-screen capture overlay presented on the active display.
///
/// Covers the display with a semi-transparent dim overlay using even-odd winding so the dragged
/// selection appears clear while surroundings stay dimmed. Dimension labels show during drag.
/// Escape cancels at any time.
///
/// Manual QA notes: Overlay appearance, Escape dismiss, Retina rendering, and multi-display
/// edge cases require testing on a real macOS system. The selection state logic is unit-tested
/// separately via RegionCaptureSession.
@MainActor
final class CaptureOverlayWindow: NSWindow {
    private let session = RegionCaptureSession()
    private let onSuccess: (CGRect) -> Void
    private let onCancel: () -> Void

    init(screen: NSScreen, onSuccess: @escaping (CGRect) -> Void, onCancel: @escaping () -> Void) {
        self.onSuccess = onSuccess
        self.onCancel = onCancel
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false,
            screen: screen
        )
        level = .screenSaver
        isOpaque = false
        hasShadow = false
        backgroundColor = .clear
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let overlay = CaptureOverlayView(session: session)
        overlay.onEndDrag = { [weak self] point in self?.finalizeDrag(at: point) }
        overlay.onCancel = { [weak self] in self?.cancelCapture() }
        contentView = overlay
    }

    private func finalizeDrag(at point: CGPoint) {
        let result = session.endDrag(at: point)
        orderOut(nil)
        switch result {
        case .success(let region): onSuccess(region)
        case .cancelled: onCancel()
        }
    }

    private func cancelCapture() {
        _ = session.cancel()
        orderOut(nil)
        onCancel()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Renders the dim overlay and handles mouse and keyboard events.
@MainActor
private final class CaptureOverlayView: NSView {
    private let session: RegionCaptureSession
    var onEndDrag: ((CGPoint) -> Void)?
    var onCancel: (() -> Void)?

    init(session: RegionCaptureSession) {
        self.session = session
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        // Even-odd winding: the selection rect is a hole in the dim overlay so the
        // real screen content shows through the transparent window beneath.
        let activeRegion = session.currentRegion.flatMap { $0.isEmpty ? nil : $0 }
        let path = NSBezierPath(rect: bounds)
        if let region = activeRegion { path.append(NSBezierPath(rect: region)) }
        path.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.45).setFill()
        path.fill()

        if let region = activeRegion {
            drawSelectionBorder(region)
            drawDimensions(for: region)
        }
    }

    private func drawSelectionBorder(_ region: CGRect) {
        NSColor.white.withAlphaComponent(0.9).setStroke()
        let border = NSBezierPath(rect: region)
        border.lineWidth = 1.5
        border.stroke()
    }

    private func drawDimensions(for region: CGRect) {
        let w = Int(region.width.rounded())
        let h = Int(region.height.rounded())
        let label = "\(w) x \(h)"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white,
        ]
        let str = NSAttributedString(string: label, attributes: attrs)
        let size = str.size()
        let pad: CGFloat = 4
        let pill = CGRect(
            x: region.midX - size.width / 2 - pad,
            y: region.maxY + 6,
            width: size.width + pad * 2,
            height: size.height + pad
        )
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: pill, xRadius: 3, yRadius: 3).fill()
        str.draw(at: CGPoint(x: pill.minX + pad, y: pill.minY + pad / 2))
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        session.startDrag(at: pt)
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        session.updateDrag(to: pt)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        onEndDrag?(pt)
        needsDisplay = true
    }

    private static let escapeKeyCode: UInt16 = 53

    override func keyDown(with event: NSEvent) {
        guard event.keyCode == Self.escapeKeyCode else { super.keyDown(with: event); return }
        onCancel?()
    }
}
