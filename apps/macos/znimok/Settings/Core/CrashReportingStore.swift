import Foundation

/// Persists the "Send crash reports" preference in `UserDefaults`. A missing key reads back as
/// `true` (default ON) so first-launch is always opted in — the user explicitly opts out.
/// Foundation-only (no Sentry) so it lives in `Core` (ADR 0004) and is testable without
/// the framework.
struct CrashReportingStore {
    private let defaults: UserDefaults
    private static let key = "com.znimok.app.crashReportingEnabled"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isEnabled: Bool {
        defaults.object(forKey: Self.key) as? Bool ?? true
    }

    func setEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: Self.key)
    }
}
