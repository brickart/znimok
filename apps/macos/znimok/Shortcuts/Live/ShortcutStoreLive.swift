import Foundation

/// `UserDefaults`-backed `ShortcutStore` (ADR 0004 — the impure persistence shell). The `Shortcut` is
/// `Codable`, so it's stored as JSON `Data` under a single key. A missing or undecodable value reads
/// back as `nil`, so `ScreenshotShortcutPreference` falls back to the Cmd+Shift+1 default rather
/// than crashing on a corrupt entry.
final class ShortcutStoreLive: ShortcutStore {
    /// The `UserDefaults` key the Screenshot Shortcut is stored under.
    static let defaultsKey = "com.znimok.app.screenshotShortcut"

    private let defaults: UserDefaults
    private var key: String { Self.defaultsKey }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> Shortcut? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Shortcut.self, from: data)
    }

    func save(_ shortcut: Shortcut) {
        guard let data = try? JSONEncoder().encode(shortcut) else { return }
        defaults.set(data, forKey: key)
    }
}
