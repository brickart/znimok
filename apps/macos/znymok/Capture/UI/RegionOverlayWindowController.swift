import AppKit

/// Hosts the `RegionOverlayView` in a borderless, full-display `NSWindow` at a high window level
/// (ADR 0004 — the impure UI shell, modeled on `CapturePreviewWindowController`). The window grabs
/// mouse + key input on the **active display** and reports the overlay view's resolved gesture back
/// to the coordinator as a committed `RegionSelection` or a cancel. Losing key focus is itself a
/// back-out path (so the overlay never stays stuck covering the screen), routed through the same pure
/// `RegionOverlay` seam as the drag and Escape transitions.
@MainActor
final class RegionOverlayWindowController: NSWindowController, NSWindowDelegate {
    /// A valid drag resolved — capture this selection on the active display.
    var onCommit: (RegionSelection) -> Void = { _ in }
    /// The gesture produced nothing to capture — tear the overlay down without a capture.
    var onCancel: () -> Void = {}

    /// The overlay resolves exactly once. Tearing the window down on resolution itself resigns key,
    /// which would otherwise re-enter `resolve` via the resign-key path; this latch drops the echo.
    private var resolved = false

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
        window.delegate = self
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
    /// view first responder so mouse and key (Escape) events flow.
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

    /// Losing key focus cancels the overlay so it never stays stuck covering the screen — the same
    /// silent-cancel outcome as Escape, decided by the pure seam.
    func windowDidResignKey(_ notification: Notification) {
        resolve(RegionOverlay.outcome(for: .resignedKey))
    }

    private func resolve(_ outcome: RegionOverlayOutcome) {
        guard !resolved else { return }
        resolved = true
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
