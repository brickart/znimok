import Foundation

/// Composition root that wires each feature's `Live` implementation into its `Core`
/// protocol (ADR 0004). Features talk only through `Core` protocols; the coordinator is
/// the one place that knows about the concrete `Live*` types.
///
/// In Layer 1 Phase 2 this wires Permissions: it reads the current grants (and the capture-probe)
/// through the pure `PermissionSetupState` and presents the Permission Setup window only when a
/// permission is missing or needs a relaunch. A capture request re-shows the setup window whenever
/// permissions are incomplete (PRD User Story 13); the real capture gate and triggering arrive with
/// Layer 1 Phase 3.
@MainActor
final class AppCoordinator {
    private let permissions: PermissionsService = PermissionsLive()

    /// Retained while open so the window outlives `start()`; released when the user closes it.
    private var permissionSetup: PermissionSetupWindowController?

    /// Wires feature `Live` impls into their `Core` protocols, then shows Permission Setup if a
    /// required permission is missing.
    func start() {
        Task { await showPermissionSetupIfNeeded() }
    }

    /// Action for the menu's **Take Screenshot** item. Until the capture gate (Phase 3), a capture
    /// request with incomplete permissions re-shows Permission Setup rather than failing silently
    /// (PRD User Story 13); with everything granted it is a no-op pending real capture.
    func takeScreenshot() {
        Task { await showPermissionSetupIfNeeded() }
    }

    /// Present the Permission Setup window only when permissions aren't complete — a permission is
    /// missing, or Screen Recording reads granted but the capture-probe says it needs a relaunch
    /// (PRD User Stories 5, 10).
    private func showPermissionSetupIfNeeded() async {
        let grants = permissions.currentGrants()
        let probe = grants.screenRecording ? await permissions.probeCapture() : .notRun
        let state = PermissionSetupState(grants: grants, captureProbe: probe)
        guard state.shouldPresent else { return }
        presentPermissionSetup()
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
