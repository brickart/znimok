import AppKit

/// The Capture Overlay's drawing + input surface (ADR 0004 — the thin AppKit shell over the pure
/// `RegionOverlay` decision seam). It fills its borderless, display-sized window and renders the
/// **hybrid** look locked in CONTEXT.md ("Capture Overlay"): full-screen crosshair guide lines that
/// follow the pointer immediately (so the overlay is visibly live even before a drag), and — once a
/// drag begins — a selection rectangle, a 1.5pt accent border, a live `W × H px` size badge anchored
/// to the selection, and a 20% dim that fades in *outside* the selection.
///
/// Mouse points arrive in the view's bottom-left coordinate space and are flipped into the top-left,
/// display-local points `RegionSelection` expects before the gesture is resolved through
/// `RegionOverlay.outcomeForDrag(...)`. That geometry/decision is unit-tested in
/// `RegionOverlayOutcomeTests`, so this view stays a hand-run-verified shell.
final class RegionOverlayView: NSView {
    /// Reports the resolved gesture (commit a selection or cancel) to the window controller.
    var onOutcome: (RegionOverlayOutcome) -> Void = { _ in }

    /// The active display's backing scale and point size — used to flip view points into top-left
    /// display-local space and to size the output-pixel badge.
    private let scale: CGFloat
    private let displayPointSize: CGSize

    // Tuned hybrid values (resolved by the hand-run prototype, locked in CONTEXT.md).
    private static let dimAlpha: CGFloat = 0.20
    private static let borderWidth: CGFloat = 1.5
    private static let crosshairWidth: CGFloat = 1
    private static let fadeDuration: CFTimeInterval = 0.15
    private static let labelFontSize: CGFloat = 11

    /// The pointer in view points (bottom-left origin); drives the crosshair guide lines.
    private var pointer: CGPoint = .zero
    /// The drag's anchor in view points, set on mouse-down and cleared when the gesture resolves.
    private var dragAnchor: CGPoint?

    private let crosshairLayer = CAShapeLayer()
    private let dimLayer = CAShapeLayer()
    private let borderLayer = CAShapeLayer()
    private let badgeLayer = CATextLayer()

    init(scale: CGFloat, displayPointSize: CGSize) {
        self.scale = scale
        self.displayPointSize = displayPointSize
        super.init(frame: CGRect(origin: .zero, size: displayPointSize))
        wantsLayer = true
        autoresizingMask = [.width, .height]
        configureLayers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var displayBounds: CGRect { CGRect(origin: .zero, size: displayPointSize) }

    // MARK: Layers

    private func configureLayers() {
        // Full-screen guide lines — the immediate "overlay is live" affordance, drawn ourselves so it
        // never depends on the window owning key-window cursor rects.
        crosshairLayer.strokeColor = NSColor.white.withAlphaComponent(0.6).cgColor
        crosshairLayer.fillColor = NSColor.clear.cgColor
        crosshairLayer.lineWidth = Self.crosshairWidth
        crosshairLayer.shadowColor = NSColor.black.cgColor
        crosshairLayer.shadowOpacity = 0.5
        crosshairLayer.shadowRadius = 1
        crosshairLayer.shadowOffset = .zero

        dimLayer.fillColor = NSColor.black.withAlphaComponent(Self.dimAlpha).cgColor
        dimLayer.fillRule = .evenOdd
        dimLayer.opacity = 0

        borderLayer.fillColor = NSColor.clear.cgColor
        borderLayer.strokeColor = NSColor.controlAccentColor.cgColor
        borderLayer.lineWidth = Self.borderWidth
        borderLayer.opacity = 0

        configureLabel(badgeLayer)
        badgeLayer.opacity = 0

        for sublayer in [crosshairLayer, dimLayer, borderLayer, badgeLayer] {
            sublayer.contentsScale = scale
            layer?.addSublayer(sublayer)
        }
    }

    private func configureLabel(_ label: CATextLayer) {
        label.font = labelFont
        label.fontSize = Self.labelFontSize
        label.foregroundColor = NSColor.white.cgColor
        label.backgroundColor = NSColor.black.withAlphaComponent(0.65).cgColor
        label.alignmentMode = .center
        label.cornerRadius = 3
        label.contentsScale = scale
    }

    private var labelFont: NSFont {
        .monospacedSystemFont(ofSize: Self.labelFontSize, weight: .medium)
    }

    // MARK: Input

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds,
                                       options: [.activeAlways, .mouseMoved, .inVisibleRect],
                                       owner: self))
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        pointer = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        updateCrosshair()
    }

    override func mouseMoved(with event: NSEvent) {
        pointer = convert(event.locationInWindow, from: nil)
        updateCrosshair()
    }

    override func mouseDown(with event: NSEvent) {
        pointer = convert(event.locationInWindow, from: nil)
        dragAnchor = pointer
        hideCrosshair()
        revealDragChrome()
        updateSelectionLayers()
    }

    override func mouseDragged(with event: NSEvent) {
        pointer = convert(event.locationInWindow, from: nil)
        updateSelectionLayers()
    }

    override func mouseUp(with event: NSEvent) {
        pointer = convert(event.locationInWindow, from: nil)
        guard let anchor = dragAnchor else { return }
        dragAnchor = nil
        onOutcome(RegionOverlay.outcome(for: .dragCompleted(from: topLeft(anchor),
                                                            to: topLeft(pointer),
                                                            displayBounds: displayBounds,
                                                            scale: scale)))
    }

    /// Escape backs out of the overlay — mid-drag or not — without taking a capture. AppKit routes
    /// the Escape key to `cancelOperation(_:)` on the first responder, so the overlay never relies on
    /// matching a raw key code.
    override func cancelOperation(_ sender: Any?) {
        dragAnchor = nil
        onOutcome(RegionOverlay.outcome(for: .escape))
    }

    // MARK: Chrome

    /// Draw the full-screen crosshair guide lines through the current pointer.
    private func updateCrosshair() {
        withoutImplicitAnimation {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: pointer.y))
            path.addLine(to: CGPoint(x: bounds.width, y: pointer.y))
            path.move(to: CGPoint(x: pointer.x, y: 0))
            path.addLine(to: CGPoint(x: pointer.x, y: bounds.height))
            crosshairLayer.path = path
        }
    }

    /// Once a drag starts the guide lines give way to the selection rectangle.
    private func hideCrosshair() {
        withoutImplicitAnimation { crosshairLayer.opacity = 0 }
    }

    /// Fade the 20% outside-dim in on drag start and reveal the selection border + size badge.
    private func revealDragChrome() {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = Self.fadeDuration
        dimLayer.add(fade, forKey: "fadeIn")
        dimLayer.opacity = 1
        borderLayer.opacity = 1
        badgeLayer.opacity = 1
    }

    private func updateSelectionLayers() {
        guard let anchor = dragAnchor else { return }
        let rect = viewRect(anchor: anchor, point: pointer)

        withoutImplicitAnimation {
            let dimPath = CGMutablePath()
            dimPath.addRect(bounds)
            dimPath.addRect(rect)
            dimLayer.path = dimPath
            borderLayer.path = CGPath(rect: rect, transform: nil)

            let selection = RegionSelection(from: topLeft(anchor), to: topLeft(pointer))
                .clamped(to: displayBounds)
            // Anchor the size badge just above the selection's top-left corner so it reads as the
            // selection's size without sitting under the dragging cursor.
            position(badgeLayer, text: selection.sizeBadge(scale: scale),
                     at: CGPoint(x: rect.minX, y: rect.maxY + 6))
        }
    }

    // MARK: Geometry helpers

    /// Flip a view point (bottom-left origin) into top-left, display-local points — the space
    /// `RegionSelection` and `SCStreamConfiguration.sourceRect` use.
    private func topLeft(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: displayPointSize.height - point.y)
    }

    private func viewRect(anchor: CGPoint, point: CGPoint) -> CGRect {
        CGRect(x: min(anchor.x, point.x),
               y: min(anchor.y, point.y),
               width: abs(point.x - anchor.x),
               height: abs(point.y - anchor.y))
    }

    private func position(_ label: CATextLayer, text: String, at origin: CGPoint) {
        label.string = text
        let textSize = (text as NSString).size(withAttributes: [.font: labelFont])
        label.frame = CGRect(origin: origin,
                             size: CGSize(width: ceil(textSize.width) + 12,
                                          height: ceil(textSize.height) + 6))
    }

    /// Layer geometry changes during a drag must be instantaneous, not implicitly animated, or the
    /// selection rectangle visibly lags the pointer.
    private func withoutImplicitAnimation(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }
}
