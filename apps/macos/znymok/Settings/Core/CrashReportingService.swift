import Foundation

/// What the Settings UI needs from the crash-reporting layer: the current opt-in state and
/// the ability to change it. `CrashReportingLive` is the Sentry-backed impl; tests/previews
/// can substitute a stub. All entry points are main-actor-bound because every call originates
/// in the Settings window or the coordinator's `start()`.
@MainActor
protocol CrashReportingService: AnyObject {
    /// Whether crash reports are currently being sent. Default ON (true), persisted.
    var isEnabled: Bool { get }
    /// Start crash reporting if the preference is ON; called once at launch.
    func initialize()
    /// Persist the new state and start or stop the crash reporter accordingly.
    func setEnabled(_ enabled: Bool)
}
