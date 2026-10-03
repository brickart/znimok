import Combine
import Foundation

/// Persists the **Clean Style** preference (CONTEXT.md "Clean Style") in `UserDefaults`. A missing key
/// reads back as `false` — Hand-Drawn Style is the default; the user explicitly opts into Clean Style.
/// Foundation-only so it lives in `Core` (ADR 0004) and is testable without the app.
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

/// The one app-wide **Clean Style** preference, live: the Settings Window's toggle writes it and every
/// open Temporary Editor observes `isOn`, so flipping it restyles the canvas, the inline text field and
/// the next export immediately — no relaunch, no reopen. The coordinator owns the single instance.
@MainActor
final class CleanStylePreference: ObservableObject {
    /// Whether Clean Style is on. Default off (Hand-Drawn Style); persisted across launches.
    @Published private(set) var isOn: Bool

    private let store: CleanStyleStore

    init(store: CleanStyleStore = CleanStyleStore()) {
        self.store = store
        self.isOn = store.isOn
    }

    /// Persist the new state and publish it to every observer.
    func set(_ on: Bool) {
        store.setOn(on)
        isOn = on
    }
}
