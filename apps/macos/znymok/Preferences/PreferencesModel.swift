import Combine

/// Backs the MVP Preferences surface. Owns the current Screenshot Shortcut, validates and persists
/// changes, and exposes a reset to the development default.
///
/// Deliberately AppKit-free so the configuration contract can be unit-tested without driving the
/// native recorder or registering a real global hotkey. MVP Preferences stays limited to the
/// shortcut; appearance, export, AI, and history settings are out of scope.
final class PreferencesModel: ObservableObject {
    @Published private(set) var screenshotShortcut: ScreenshotShortcut

    private let store: ShortcutStoring

    init(store: ShortcutStoring) {
        self.store = store
        self.screenshotShortcut = store.load() ?? .developmentDefault
    }

    /// Applies a newly recorded shortcut. Invalid combos (no usable modifier, or no key) are
    /// rejected so the previous shortcut is kept. Returns whether the change was accepted.
    @discardableResult
    func updateShortcut(_ shortcut: ScreenshotShortcut) -> Bool {
        guard shortcut.isValid else { return false }
        screenshotShortcut = shortcut
        store.save(shortcut)
        return true
    }

    /// Restores the Cmd+Shift+1 development default and persists it.
    func resetToDefault() {
        screenshotShortcut = .developmentDefault
        store.save(.developmentDefault)
    }
}
