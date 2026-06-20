import Foundation

/// What the Settings UI needs from the impure launch-at-login layer, expressed without
/// `ServiceManagement` so the feature depends only on this `Core` seam (ADR 0004). `LaunchAtLoginLive`
/// is the real `SMAppService.mainApp`; tests/previews can substitute a stub. `isEnabled` is re-read
/// each time the Settings window appears so the toggle never goes stale against System Settings →
/// Login Items, and a thrown `enable()`/`disable()` reverts the toggle silently (no alert).
@MainActor
protocol LaunchAtLoginService: AnyObject {
    /// Whether Znymok is currently registered to launch at login, read live from the system.
    var isEnabled: Bool { get }
    /// Register Znymok as a login item; throws if the system rejects the change.
    func enable() throws
    /// Unregister Znymok as a login item; throws if the system rejects the change.
    func disable() throws
}
