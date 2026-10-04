import Foundation

/// Persists the **Clean Style** preference (CONTEXT.md "Clean Style") in `UserDefaults`. A missing
/// key reads back as `false` — Hand-Drawn Style is the default; the user explicitly opts into Clean
/// Style. Foundation-only so it lives in `Core` (ADR 0004) and is testable without the app.
struct CleanStyleStore {
    private let defaults: UserDefaults
    private static let key = "com.znymok.app.cleanStyle"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isOn: Bool {
        defaults.bool(forKey: Self.key)
    }

    func setOn(_ on: Bool) {
        defaults.set(on, forKey: Self.key)
    }
}
