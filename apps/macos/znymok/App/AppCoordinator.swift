import Foundation

/// Composition root that wires each feature's `Live` implementation into its `Core`
/// protocol (ADR 0004). Features talk only through `Core` protocols; the coordinator is
/// the one place that knows about the concrete `Live*` types.
///
/// In Layer 1 Phase 1 this is a thin placeholder — Permissions, Capture, and Shortcuts
/// wiring land in later slices. `takeScreenshot()` is intentionally a no-op for now; real
/// triggering arrives with the capture gate (Layer 1 Phase 3).
@MainActor
final class AppCoordinator {
    /// Wires feature `Live` impls into their `Core` protocols. Empty until features arrive.
    func start() {
        // Feature wiring (Permissions, Capture, Shortcuts) is added in later Layer 1 slices.
    }

    /// Action for the menu's **Take Screenshot** item. No-op until the capture gate slice.
    func takeScreenshot() {
        // Intentionally empty for now — see Layer 1 PRD, Phase 3 (triggers + gate).
    }
}
