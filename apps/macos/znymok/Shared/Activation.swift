import AppKit

/// Pure rule mapping the number of open Znymok windows to the app's activation policy.
///
/// Znymok is a menu-bar utility (`LSUIElement`): it stays `.accessory` (no Dock icon)
/// while no window is open and flips to `.regular` (Dock icon visible) the moment one is.
/// Kept pure and unit-tested (`ActivationTests`) so the policy decision is verified without
/// launching the app — `AppDelegate` owns the impure side of observing windows and applying
/// the result. Lives in `Shared/` per ADR 0004.
enum Activation {
    /// Activation policy for the given count of open Znymok windows.
    static func policy(forOpenWindowCount count: Int) -> NSApplication.ActivationPolicy {
        count > 0 ? .regular : .accessory
    }

    /// Activation policy for a given set of app windows. An ordinary on-screen window (one that
    /// is visible and can become main) means a Dock icon; the `MenuBarExtra` status item and
    /// other non-main panels don't count. Pure given its input, so it's unit-tested directly
    /// without launching the app — `AppDelegate` owns the impure side of observing windows.
    static func policy(forWindows windows: [NSWindow]) -> NSApplication.ActivationPolicy {
        let count = windows.filter { $0.isVisible && $0.canBecomeMain }.count
        return policy(forOpenWindowCount: count)
    }
}
