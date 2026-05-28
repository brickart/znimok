import XCTest
@testable import Znymok

final class PreferencesModelTests: XCTestCase {
    /// In-memory `ShortcutStoring` so model behaviour is tested without real persistence or any
    /// native global-shortcut machinery.
    private final class InMemoryShortcutStore: ShortcutStoring {
        private(set) var saved: ScreenshotShortcut?

        init(initial: ScreenshotShortcut? = nil) {
            saved = initial
        }

        func load() -> ScreenshotShortcut? { saved }

        func save(_ shortcut: ScreenshotShortcut) {
            saved = shortcut
        }
    }

    func test_newModel_withEmptyStore_usesDevelopmentDefault() {
        let model = PreferencesModel(store: InMemoryShortcutStore())
        XCTAssertEqual(model.screenshotShortcut, .developmentDefault)
    }

    func test_newModel_loadsPersistedShortcut() {
        let persisted = ScreenshotShortcut(keyCode: 15, character: "r", modifiers: [.command, .option])
        let model = PreferencesModel(store: InMemoryShortcutStore(initial: persisted))
        XCTAssertEqual(model.screenshotShortcut, persisted)
    }

    func test_updateShortcut_acceptsValidAndPersists() {
        let store = InMemoryShortcutStore()
        let model = PreferencesModel(store: store)
        let new = ScreenshotShortcut(keyCode: 15, character: "r", modifiers: [.command, .option])

        XCTAssertTrue(model.updateShortcut(new))
        XCTAssertEqual(model.screenshotShortcut, new)
        XCTAssertEqual(store.saved, new)
    }

    func test_updateShortcut_rejectsInvalidAndKeepsPrevious() {
        let store = InMemoryShortcutStore()
        let model = PreferencesModel(store: store)
        let invalid = ScreenshotShortcut(keyCode: 18, character: "1", modifiers: [.shift])

        XCTAssertFalse(model.updateShortcut(invalid))
        XCTAssertEqual(model.screenshotShortcut, .developmentDefault)
        XCTAssertNil(store.saved)
    }

    func test_configuredShortcut_survivesRestart() {
        // Simulate an app restart by building a fresh model over the same persistent store.
        let store = InMemoryShortcutStore()
        let configured = ScreenshotShortcut(keyCode: 11, character: "b", modifiers: [.command, .control])

        let firstLaunch = PreferencesModel(store: store)
        firstLaunch.updateShortcut(configured)

        let secondLaunch = PreferencesModel(store: store)
        XCTAssertEqual(secondLaunch.screenshotShortcut, configured)
    }

    func test_resetToDefault_restoresDevelopmentDefaultAndPersists() {
        let store = InMemoryShortcutStore()
        let model = PreferencesModel(store: store)
        model.updateShortcut(ScreenshotShortcut(keyCode: 15, character: "r", modifiers: [.command]))

        model.resetToDefault()

        XCTAssertEqual(model.screenshotShortcut, .developmentDefault)
        XCTAssertEqual(store.saved, .developmentDefault)
    }

    func test_userDefaultsStore_roundTripsAcrossInstances() throws {
        let suiteName = "ScreenshotShortcutStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let shortcut = ScreenshotShortcut(keyCode: 15, character: "r", modifiers: [.command, .shift])
        UserDefaultsShortcutStore(defaults: defaults).save(shortcut)

        // A second store instance over the same defaults mimics a relaunch reading prior state.
        let reloaded = UserDefaultsShortcutStore(defaults: defaults).load()
        XCTAssertEqual(reloaded, shortcut)
    }

    func test_userDefaultsStore_returnsNilWhenEmpty() throws {
        let suiteName = "ScreenshotShortcutStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertNil(UserDefaultsShortcutStore(defaults: defaults).load())
    }
}
