import Foundation
import os.log

/// Composition root that wires each feature's `Live` implementation into its `Core`
/// protocol (ADR 0004). Features talk only through `Core` protocols; the coordinator is
/// the one place that knows about the concrete `Live*` types.
///
/// In Layer 1 Phase 3 this wires Triggers + the capture gate: it starts the global Cmd+Shift+1
/// monitor (`ShortcutsLive`) and routes both that hotkey and the menu's **Take Screenshot** item
/// through the pure `CaptureGate`, so permission handling is identical regardless of trigger. A
/// missing permission re-shows Permission Setup (PRD User Story 13); with everything granted the
/// gate's `proceed` path is reached. The actual capture is stubbed/logged in this slice — real
/// capture lands in the next slice.
@MainActor
final class AppCoordinator {
    private let permissions: PermissionsService = PermissionsLive()
    private let shortcuts: ShortcutMonitor = ShortcutsLive()

    /// Retained while open so the window outlives `start()`; released when the user closes it.
    private var permissionSetup: PermissionSetupWindowController?

    /// True while a capture is running, so a second trigger is dropped rather than overlapped
    /// (`CaptureGate` `.ignore`). The stub capture below is synchronous, so this is the seam the
    /// real async capture will hold across its lifetime in the next slice.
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
            performCapture()
        }
    }

    /// Stubbed capture for this slice: reaching here proves the trigger → gate → proceed path works
    /// end to end. Real `SCScreenshotManager` capture (ADR 0002) replaces this in the next slice.
    private func performCapture() {
        captureInFlight = true
        log.notice("Capture gate: proceed — stub capture (real capture arrives in the next slice)")
        captureInFlight = false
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
