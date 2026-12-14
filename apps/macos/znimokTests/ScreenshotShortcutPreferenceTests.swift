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
        defaults.set(Data("not a shortcut".utf8), forKey: ShortcutStoreLive.defaultsKey)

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

/// Tests for the global hotkey being off while a **Shortcut Recorder** recording is in progress
/// (#149): the owner carries the recording flag beside the shortcut, and the coordinator maps the
/// resulting `HotkeyBinding` onto the `ShortcutMonitor` with `follow(_:)`. A fake monitor stands in
/// for the CGEventTap.
@MainActor
final class HotkeySuspendedWhileRecordingTests: XCTestCase {
    private let controlF = Shortcut(keyCode: 0x03, modifiers: [.control])
    private let optionA = Shortcut(keyCode: 0x00, modifiers: [.option])

    /// Wire an owner to a fake monitor the way `AppCoordinator` does, through the protocol.
    private func makeWiring(stored: Shortcut? = nil)
        -> (ScreenshotShortcutService, FakeShortcutMonitor, AnyCancellable) {
        let preference: ScreenshotShortcutService =
            ScreenshotShortcutPreference(store: InMemoryShortcutStore(stored: stored))
        let monitor = FakeShortcutMonitor()
        let subscription = monitor.follow(preference.hotkey)
        return (preference, monitor, subscription)
    }

    func testTheHotkeyIsOnAndBoundToTheStoredShortcutWhenNotRecording() {
        let (_, monitor, subscription) = makeWiring(stored: controlF)
        XCTAssertFalse(monitor.isSuspended)
        XCTAssertEqual(monitor.boundShortcut, controlF)
        subscription.cancel()
    }

    func testTheHotkeyIsOffWhileARecordingIsInProgress() {
        let (preference, monitor, subscription) = makeWiring(stored: controlF)

        preference.setRecording(true)

        XCTAssertTrue(monitor.isSuspended)
        subscription.cancel()
    }

    /// The new combo is set while the recording flag is still up; the hotkey must stay off until
    /// the recording ends, then come back bound to the new combo.
    func testAfterCommitTheHotkeyIsBackOnAndBoundToTheNewShortcut() {
        let (preference, monitor, subscription) = makeWiring(stored: controlF)
        preference.setRecording(true)

        preference.set(optionA)
        XCTAssertTrue(monitor.isSuspended, "still off until the recording ends")
        preference.setRecording(false)

        XCTAssertFalse(monitor.isSuspended)
        XCTAssertEqual(monitor.boundShortcut, optionA)
        subscription.cancel()
    }

    /// Escape, click-away and window close all end the recording with no new combo.
    func testAfterCancelTheHotkeyIsBackOnAndBoundToTheUnchangedShortcut() {
        let (preference, monitor, subscription) = makeWiring(stored: controlF)
        preference.setRecording(true)

        preference.setRecording(false)

        XCTAssertFalse(monitor.isSuspended)
        XCTAssertEqual(monitor.boundShortcut, controlF)
        subscription.cancel()
    }

    /// Rebinding recreates the CGEventTap, so a recording that ends with the combo unchanged (a
    /// cancel) must only resume the hotkey, not rebind it.
    func testEndingARecordingWithTheComboUnchangedDoesNotRebind() {
        let (preference, monitor, subscription) = makeWiring(stored: controlF)
        XCTAssertEqual(monitor.updateCount, 1, "bound once to the stored combo")

        preference.setRecording(true)
        preference.setRecording(false)
        preference.setRecording(true)
        preference.set(controlF)
        preference.setRecording(false)

        XCTAssertEqual(monitor.updateCount, 1)
        XCTAssertFalse(monitor.isSuspended)
        subscription.cancel()
    }

    func testEndingARecordingWithANewComboRebindsOnce() {
        let (preference, monitor, subscription) = makeWiring(stored: controlF)

        preference.setRecording(true)
        preference.set(optionA)
        preference.setRecording(false)

        XCTAssertEqual(monitor.updateCount, 2)
        XCTAssertEqual(monitor.boundShortcut, optionA)
        subscription.cancel()
    }

    /// Off while, and only while, recording: the flag going down twice or up twice changes nothing.
    func testTheBindingIsPublishedOnlyWhenItChanges() {
        let preference = ScreenshotShortcutPreference(store: InMemoryShortcutStore(stored: controlF))
        var seen: [HotkeyBinding] = []
        let subscription = preference.hotkey.sink { seen.append($0) }

        preference.setRecording(false)
        preference.setRecording(true)
        preference.setRecording(true)
        preference.set(optionA)
        preference.setRecording(false)
        preference.setRecording(false)

        XCTAssertEqual(seen, [.bound(controlF), .suspended, .bound(optionA)])
        subscription.cancel()
    }

    /// The recording flag is not part of the shortcut: `changes` still reports only the combo.
    func testTheRecordingFlagDoesNotRepublishTheShortcut() {
        let preference = ScreenshotShortcutPreference(store: InMemoryShortcutStore(stored: controlF))
        var seen: [Shortcut] = []
        let subscription = preference.changes.sink { seen.append($0) }

        preference.setRecording(true)
        preference.setRecording(false)

        XCTAssertEqual(seen, [controlF])
        subscription.cancel()
    }

    /// Following a binding only rebinds, suspends and resumes; it never starts a monitor. Starting
    /// stays the coordinator's job, so a monitor that never started is not turned on by a
    /// recording.
    func testFollowingABindingNeverStartsTheMonitor() {
        let (preference, monitor, subscription) = makeWiring(stored: controlF)

        preference.setRecording(true)
        preference.setRecording(false)

        XCTAssertEqual(monitor.startCount, 0)
        subscription.cancel()
    }
}

/// A `ShortcutMonitor` that records what it is asked to do: the combo it is bound to and whether
/// the hotkey is suspended.
@MainActor
private final class FakeShortcutMonitor: ShortcutMonitor {
    private(set) var boundShortcut: Shortcut?
    private(set) var isSuspended = false
    private(set) var startCount = 0
    private(set) var updateCount = 0

    func start(onTrigger: @escaping () -> Void) { startCount += 1 }
    func update(to shortcut: Shortcut) {
        boundShortcut = shortcut
        updateCount += 1
    }
    func suspend() { isSuspended = true }
    func resume() { isSuspended = false }
    func stop() {}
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
