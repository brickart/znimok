import Foundation

/// Composition root that wires each feature's `Live` implementation into its `Core`
/// protocol (ADR 0004). Features talk only through `Core` protocols; the coordinator is
/// the one place that knows about the concrete `Live*` types.
///
/// In Layer 1 Phase 2 this wires Permissions: it reads the current grants through the pure
/// `PermissionSetupState` and presents the Permission Setup window only when a permission is
/// missing. `takeScreenshot()` is still a no-op; real triggering and re-show-on-capture arrive
/// with the capture gate (Layer 1 Phase 3) and liveness (next slice).
@MainActor
final class AppCoordinator {
    private let permissions: PermissionsService = PermissionsLive()

    /// Retained while open so the window outlives `start()`; released when the user closes it.
    private var permissionSetup: PermissionSetupWindowController?

    /// Wires feature `Live` impls into their `Core` protocols, then shows Permission Setup if a
    /// required permission is missing.
    func start() {
        showPermissionSetupIfNeeded()
    }

    /// Action for the menu's **Take Screenshot** item. No-op until the capture gate slice.
    func takeScreenshot() {
        // Intentionally empty for now — see Layer 1 PRD, Phase 3 (triggers + gate).
    }

    /// Present the Permission Setup window only when a permission is missing (PRD User Story 5).
    private func showPermissionSetupIfNeeded() {
        let state = PermissionSetupState(grants: permissions.currentGrants())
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
