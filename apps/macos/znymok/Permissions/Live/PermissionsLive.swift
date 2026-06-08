import AppKit
import ApplicationServices
import CoreGraphics

/// The impure permission shell (ADR 0004): reads the real TCC grant state and opens System
/// Settings panes. This Layer 1 slice reads grants on demand (`currentGrants()`) and deep-links to
/// the right Settings pane; live re-detection (re-check on re-activation + a light poll), the
/// capture-probe, and the Relaunch popup arrive in the next slice (#17). Verified by hand-running.
@MainActor
final class PermissionsLive: PermissionsService {
    func currentGrants() -> PermissionGrants {
        PermissionGrants(
            screenRecording: CGPreflightScreenCaptureAccess(),
            accessibility: AXIsProcessTrusted()
        )
    }

    func openSettings(for permission: RequiredPermission) {
        guard let url = URL(string: permission.settingsURLString) else { return }
        NSWorkspace.shared.open(url)
    }
}
