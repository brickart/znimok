import AppKit
import os.log

/// Composition root that wires each feature's `Live` implementation into its `Core`
/// protocol (ADR 0004). Features talk only through `Core` protocols; the coordinator is
/// the one place that knows about the concrete `Live*` types.
///
/// In Layer 1 Phase 3 this wires Triggers + the capture gate: it starts the global Cmd+Shift+1
/// monitor (`ShortcutsLive`) and routes both that hotkey and the menu's **Take Screenshot** item
/// through the pure `CaptureGate`, so permission handling is identical regardless of trigger. A
/// missing permission re-shows Permission Setup (PRD User Story 13); with everything granted the
/// gate's `proceed` path captures the full active display (`CaptureLive`) and shows it in the
/// throwaway Capture Preview window.
@MainActor
final class AppCoordinator {
    private let permissions: PermissionsService = PermissionsLive()
    private let shortcuts: ShortcutMonitor = ShortcutsLive()
    private let capture: ScreenCapture = CaptureLive()

    /// Retained while open so the window outlives `start()`; released when the user closes it.
    private var permissionSetup: PermissionSetupWindowController?

    /// The throwaway Capture Preview for the latest capture, retained while open. Held so a new
    /// capture can replace the previous preview rather than stacking windows.
    private var capturePreview: CapturePreviewWindowController?

    /// The interactive Capture Overlay, retained for the whole selection session and released when
    /// the gesture resolves (commit or cancel), so a second trigger can't stack a second overlay.
    private var regionOverlay: RegionOverlayWindowController?

    /// True for the **entire overlay session** — held from presenting the overlay through the
    /// commit's capture (or a cancel), so the gate drops a second trigger while a selection is in
    /// progress (`CaptureGate` `.ignore`) rather than stacking overlays.
    private var captureInFlight = false

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "Capture")

    /// Wires feature `Live` impls into their `Core` protocols: starts the global hotkey monitor and
    /// shows Permission Setup if a required permission is missing.
    func start() {
        shortcuts.start { [weak self] in self?.requestCapture() }
        Task { await showPermissionSetupIfNeeded() }
    }

    /// Action for the menu's **Take Screenshot** item — the always-available trigger that works
    /// even before the Accessibility permission lets the hotkey deliver events.
    func takeScreenshot() {
        requestCapture()
    }

    /// The single capture entry point both triggers (hotkey + menu) flow through, so the gate sees
    /// every request identically.
    private func requestCapture() {
        Task { await routeCapture() }
    }

    /// Read the current permission state, then let the pure `CaptureGate` decide: proceed, re-show
    /// Permission Setup, or drop the trigger.
    private func routeCapture() async {
        let permissionsComplete = await currentSetupState().isComplete
        switch CaptureGate.decide(permissionsComplete: permissionsComplete,
                                  captureInFlight: captureInFlight) {
        case .ignore:
            return
        case .routeToSetup:
            presentPermissionSetup()
        case .proceed:
            presentRegionOverlay()
        }
    }

    /// Present the interactive Capture Overlay on the active display — the display containing the
    /// cursor — instead of capturing immediately. `captureInFlight` is raised here and held for the
    /// whole session (present → commit/cancel), so a second trigger while the overlay is up is
    /// dropped by the gate (`.ignore`) rather than stacking a second overlay.
    private func presentRegionOverlay() {
        guard regionOverlay == nil, let screen = activeScreen() else { return }
        captureInFlight = true
        let controller = RegionOverlayWindowController(screen: screen)
        controller.onCommit = { [weak self] selection in self?.commitRegion(selection) }
        controller.onCancel = { [weak self] in self?.dismissRegionOverlay() }
        regionOverlay = controller
        controller.present()
    }

    /// A valid drag committed — capture exactly that region while the overlay is still up, excluding
    /// the overlay's own window so its chrome (crosshair/badge/dim) never bakes into the shot, then
    /// tear the overlay down and show the result in the Capture Preview.
    private func commitRegion(_ selection: RegionSelection) {
        let excluded = regionOverlay?.overlayWindowID.map { [$0] } ?? []
        Task { [weak self] in
            defer { self?.dismissRegionOverlay() }
            do {
                guard let captured = try await self?.capture.captureRegion(
                    selection, excludingWindowIDs: excluded) else { return }
                self?.presentCapturePreview(captured)
            } catch {
                self?.log.error("Region capture failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Tear down the overlay and clear `captureInFlight`, ending the session so the next trigger
    /// works. Reached on commit completion and (Slice 3 hardens the rest) a silent cancel.
    private func dismissRegionOverlay() {
        regionOverlay?.dismiss()
        regionOverlay = nil
        captureInFlight = false
    }

    /// The display containing the cursor (the active display), or the main screen as a fallback.
    private func activeScreen() -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
    }

    /// Show the freshly captured image in a throwaway Capture Preview window, replacing any previous
    /// preview so windows don't stack. Opening it flips the Dock icon on via the `Activation` rule.
    private func presentCapturePreview(_ captured: CapturedImage) {
        capturePreview?.close()
        let controller = CapturePreviewWindowController(captured: captured)
        controller.onWindowClose = { [weak self] in self?.capturePreview = nil }
        capturePreview = controller
        controller.present()
    }

    /// Present the Permission Setup window only when permissions aren't complete — a permission is
    /// missing, or Screen Recording reads granted but the capture-probe says it needs a relaunch
    /// (PRD User Stories 5, 10).
    private func showPermissionSetupIfNeeded() async {
        guard await currentSetupState().shouldPresent else { return }
        presentPermissionSetup()
    }

    /// The live Permission Setup state: current grants plus the capture-probe (only run once Screen
    /// Recording reads granted, since the probe is meaningless otherwise).
    private func currentSetupState() async -> PermissionSetupState {
        let grants = permissions.currentGrants()
        let probe = grants.screenRecording ? await permissions.probeCapture() : .notRun
        return PermissionSetupState(grants: grants, captureProbe: probe)
    }

    private func presentPermissionSetup() {
        if permissionSetup == nil {
            let controller = PermissionSetupWindowController(service: permissions)
            controller.onWindowClose = { [weak self] in self?.permissionSetup = nil }
            permissionSetup = controller
        }
        permissionSetup?.present()
    }
}
