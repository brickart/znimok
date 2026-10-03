import Foundation

/// What the Settings UI needs from the **Clean Style** preference: its current state and the
/// ability to change it. `CleanStyleLive` is the persisted, observable impl; the coordinator hands
/// the open editor its changes as a plain rendering publisher, so the Editor never depends on
/// Settings (ADR 0004). Tests/previews can substitute a stub.
@MainActor
protocol CleanStyleService: AnyObject {
    /// Whether Clean Style is on. Default off (Hand-Drawn Style), persisted.
    var isOn: Bool { get }
    /// Persist the new state and pass it on to the open editor.
    func setOn(_ on: Bool)
}
