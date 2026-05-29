import Combine

/// Owns the configured Screenshot Shortcut, validates and persists changes, and exposes a reset
/// to the development default.
///
/// Deliberately AppKit-free so the configuration contract can be unit-tested without driving the
/// native recorder or registering a real global hotkey.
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

    /// Restores the development default shortcut and persists it.
    func resetToDefault() {
        screenshotShortcut = .developmentDefault
        store.save(.developmentDefault)
    }
}
