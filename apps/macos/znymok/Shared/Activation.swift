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
}
