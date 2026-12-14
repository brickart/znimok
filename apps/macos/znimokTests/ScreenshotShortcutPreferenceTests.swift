import XCTest
import Combine

/// Tests for the one owner of the current **Screenshot Shortcut** (ADR 0004): the fallback to
/// Cmd+Shift+1, persisting a new combo, and publishing the current value then every change. Uses an
/// in-memory `ShortcutStore` so no real preferences are touched.
@MainActor
final class ScreenshotShortcutPreferenceTests: XCTestCase {
    func testFallsBackToCommandShiftOneWhenNothingIsStored() {
        let preference = ScreenshotShortcutPreference(store: InMemoryShortcutStore())
        XCTAssertEqual(preference.shortcut, Shortcut(keyCode: 0x12, modifiers: [.command, .shift]))
    }

    /// A corrupt stored entry must not leave the app without a hotkey: it reads back as Cmd+Shift+1.
    func testFallsBackToCommandShiftOneWhenTheStoredDataIsUndecodable() {
        let suiteName = "com.znimok.test.screenshotShortcut"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(Data("not a shortcut".utf8), forKey: "com.znimok.app.screenshotShortcut")

        let preference = ScreenshotShortcutPreference(store: ShortcutStoreLive(defaults: defaults))

        XCTAssertEqual(preference.shortcut, Shortcut(keyCode: 0x12, modifiers: [.command, .shift]))
    }

    func testSettingAShortcutPersistsAndPublishesIt() {
        let store = InMemoryShortcutStore()
        let preference = ScreenshotShortcutPreference(store: store)
        let optionA = Shortcut(keyCode: 0x00, modifiers: [.option])
        var seen: [Shortcut] = []
        let subscription = preference.changes.sink { seen.append($0) }

        preference.set(optionA)

        XCTAssertEqual(preference.shortcut, optionA)
        XCTAssertEqual(store.saved, [optionA])
        XCTAssertEqual(seen.last, optionA)
        subscription.cancel()
    }

    /// The hotkey monitor subscribes once at launch: it must get the stored combo straight away,
    /// then every later change, in order.
    func testANewSubscriberReceivesTheCurrentShortcutFirstThenEveryChange() {
        let controlF = Shortcut(keyCode: 0x03, modifiers: [.control])
        let optionA = Shortcut(keyCode: 0x00, modifiers: [.option])
        let preference = ScreenshotShortcutPreference(store: InMemoryShortcutStore(stored: controlF))
        var seen: [Shortcut] = []

        let subscription = preference.changes.sink { seen.append($0) }
        preference.set(optionA)
        preference.set(.captureDefault)

        XCTAssertEqual(seen, [controlF, optionA, Shortcut(keyCode: 0x12, modifiers: [.command, .shift])])
        subscription.cancel()
    }
}

/// A `ShortcutStore` held in memory. `stored` mirrors what `ShortcutStoreLive` returns: the last saved
/// combo, or `nil` when nothing (usable) is stored.
private final class InMemoryShortcutStore: ShortcutStore {
    var stored: Shortcut?
    private(set) var saved: [Shortcut] = []

    init(stored: Shortcut? = nil) { self.stored = stored }

    func load() -> Shortcut? { stored }

    func save(_ shortcut: Shortcut) {
        saved.append(shortcut)
        stored = shortcut
    }
}
