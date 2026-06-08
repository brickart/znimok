import AppKit

/// Hosts the `RegionOverlayView` in a borderless, full-display `NSWindow` at a high window level
/// (ADR 0004 — the impure UI shell, modeled on `CapturePreviewWindowController`). The window grabs
/// mouse + key input on the **active display** and reports the overlay view's resolved gesture back
/// to the coordinator as a committed `RegionSelection` or a cancel. Slice 3 adds the resign-key →
/// cancel transition; for now the controller is a thin shell whose decisions live in the pure
/// `RegionOverlay` seam.
@MainActor
final class RegionOverlayWindowController: NSWindowController {
    /// A valid drag resolved — capture this selection on the active display.
    var onCommit: (RegionSelection) -> Void = { _ in }
    /// The gesture produced nothing to capture — tear the overlay down without a capture.
    var onCancel: () -> Void = {}

    init(screen: NSScreen) {
        let window = RegionOverlayWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        // Above ordinary windows and the menu bar so the whole display is the selection surface.
        window.level = .screenSaver
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.acceptsMouseMovedEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        // `screen.frame` is already in global coordinates, so this lands the overlay on the cursor's
        // display and leaves every other display untouched.
        window.setFrame(screen.frame, display: false)

        let view = RegionOverlayView(scale: screen.backingScaleFactor,
                                     displayPointSize: screen.frame.size)
        window.contentView = view

        super.init(window: window)
        view.onOutcome = { [weak self] outcome in self?.resolve(outcome) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The overlay window's `CGWindowID`, so the region capture can exclude the overlay's own chrome
    /// (crosshair/badge/dim) from the shot via `SCContentFilter(excludingWindows:)`. `nil` before the
    /// window has a device-backed number.
    var overlayWindowID: CGWindowID? {
        guard let number = window?.windowNumber, number > 0 else { return nil }
        return CGWindowID(number)
    }

    /// Bring the overlay up as the key window on its display, activating the app so it receives input.
    /// Znymok is an `.accessory` agent app, so `NSApp.activate` alone doesn't reliably hand a borderless
    /// window key status — without it the crosshair cursor never shows and click-drags don't land. We
    /// activate, order front *regardless* of the app being frontmost, force key, and make the overlay
    /// view first responder so mouse (and Slice 3's key) events flow.
    func present() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
        if let content = window?.contentView { window?.makeFirstResponder(content) }
    }

    /// Order the overlay out and release its window — called once the gesture is resolved.
    func dismiss() {
        window?.orderOut(nil)
        close()
    }

    private func resolve(_ outcome: RegionOverlayOutcome) {
        switch outcome {
        case .commit(let selection): onCommit(selection)
        case .cancel: onCancel()
        }
    }
}

/// A borderless window can't become key by default; the overlay must, so it can receive mouse-moved
/// and (in Slice 3) key events. It deliberately does **not** become *main*, so the pure `Activation`
/// rule doesn't flip the Dock icon on for this transient capture surface.
private final class RegionOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}
