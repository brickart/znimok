import Foundation

/// What the capture gate decides to do with a single capture trigger — the routing layer between
/// "user wants a screenshot" and the actual capture.
enum CaptureRouting: Equatable {
    /// Permissions are complete and nothing is capturing — start the capture.
    case proceed
    /// A required permission is missing — re-show Permission Setup instead of failing silently
    /// (PRD User Story 13).
    case routeToSetup
    /// A capture is already in flight — drop this trigger so captures never overlap.
    case ignore
}

/// Pure gate between a capture trigger and the actual capture (ADR 0004). Both triggers — the
/// global Cmd+Shift+1 hotkey (`ShortcutsLive`) and the **Take Screenshot** menu item — route
/// through this one decision, so permission handling is identical regardless of how capture was
/// requested. Pure (no AppKit/TCC), so the routing is unit-tested without launching the app;
/// `AppCoordinator` owns the impure side (reading grants, presenting Setup, running the capture).
enum CaptureGate {
    /// Decide how to handle a capture trigger. An in-flight capture wins first so a rapid second
    /// trigger is dropped; otherwise complete permissions proceed and a missing permission routes
    /// to Permission Setup.
    static func decide(permissionsComplete: Bool, captureInFlight: Bool) -> CaptureRouting {
        if captureInFlight { return .ignore }
        return permissionsComplete ? .proceed : .routeToSetup
    }
}
