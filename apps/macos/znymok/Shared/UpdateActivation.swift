import AppKit

/// Pure tracker for the activation bump that surfaces Sparkle's **Auto-Update** UI from the
/// accessory (`LSUIElement`) app.
///
/// Znymok normally runs as `.accessory` (no Dock icon), so an update alert or the unobtrusive
/// "Restart to update" prompt can fail to come forward. While update UI is on screen the app is
/// bumped to `.regular` and activated; when the update session ends it is restored to whatever
/// policy it had at bump time (`.accessory` at rest, but `.regular` if a window such as Settings
/// was already open). Restoring the *captured* policy — rather than hard-coding `.accessory` —
/// keeps the Dock icon correct when an update is checked from an open window.
///
/// Sparkle's user driver can announce several "will show" phases within one update session before
/// a single "will finish", so the bump is idempotent: it captures the resting policy once and
/// restores it once. Kept pure and unit-tested (`UpdateActivationTests`) so the bookkeeping is
/// verified without launching Sparkle — `AutoUpdateLive`'s user-driver delegate owns the impure
/// side of reading and setting `NSApp.activationPolicy`. Lives in `Shared/` beside the
/// `Activation` rule it composes with (ADR 0004).
struct UpdateActivation {
    /// The policy captured when the bump began, restored when the session ends. `nil` while no
    /// update UI is showing.
    private(set) var restingPolicy: NSApplication.ActivationPolicy?

    /// True while the app is bumped for on-screen update UI.
    var isShowingUpdateUI: Bool { restingPolicy != nil }

    /// Begin showing update UI. Captures `current` as the resting policy the first time and
    /// returns `.regular` to apply. A nested call while already showing returns `nil` (nothing to
    /// change) so the original resting policy isn't overwritten with the already-bumped `.regular`.
    mutating func beginShowing(current: NSApplication.ActivationPolicy) -> NSApplication.ActivationPolicy? {
        guard restingPolicy == nil else { return nil }
        restingPolicy = current
        return .regular
    }

    /// End the update session. Returns the captured resting policy to restore, or `nil` if no
    /// bump was active (so the caller leaves the policy untouched).
    mutating func endShowing() -> NSApplication.ActivationPolicy? {
        defer { restingPolicy = nil }
        return restingPolicy
    }
}
