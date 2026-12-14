import Foundation

/// What the app needs from the **Auto-Update** layer: start background update checking at
/// launch, and run a user-initiated check from the Settings Window's "Check for Updates…"
/// action. `AutoUpdateLive` is the Sparkle-backed impl (ADR 0011); tests/previews can substitute
/// a stub. All entry points are main-actor-bound because every call originates in the coordinator's
/// `start()` or the Settings window.
@MainActor
protocol AutoUpdateService: AnyObject {
    /// Start the updater: begin daily scheduled checks and the check-on-launch. Called once at
    /// launch from the coordinator's `start()`.
    func start()
    /// Run a user-initiated update check — the Settings Window "Check for Updates…" action.
    func checkForUpdates()
}
