import Foundation

/// Persists the configured Screenshot Shortcut across launches. Abstracted behind a protocol so
/// Preferences behaviour can be tested with an in-memory fake instead of touching real storage.
protocol ShortcutStoring {
    /// Returns the persisted shortcut, or `nil` when nothing has been saved yet.
    func load() -> ScreenshotShortcut?
    func save(_ shortcut: ScreenshotShortcut)
}

/// `ShortcutStoring` backed by `UserDefaults` — enough persistence to survive an app restart
/// without introducing a settings file or database for the MVP.
final class UserDefaultsShortcutStore: ShortcutStoring {
    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "com.znymok.screenshotShortcut") {
        self.defaults = defaults
        self.key = key
    }

    func load() -> ScreenshotShortcut? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(ScreenshotShortcut.self, from: data)
    }

    func save(_ shortcut: ScreenshotShortcut) {
        guard let data = try? JSONEncoder().encode(shortcut) else { return }
        defaults.set(data, forKey: key)
    }
}
