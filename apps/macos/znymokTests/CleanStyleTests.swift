import XCTest
import Combine

/// Tests for the **Clean Style** preference (CONTEXT.md "Clean Style") — the pure `Core` store and
/// the live preference whose changes the editor follows (ADR 0004). Uses an isolated `UserDefaults` suite so
/// each test starts clean without touching real prefs.
@MainActor
final class CleanStyleTests: XCTestCase {
    private let suiteName = "com.znymok.test.cleanStyle"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    // MARK: - Store

    func testDefaultsToHandDrawn() {
        XCTAssertFalse(CleanStyleStore(defaults: defaults).isOn, "Clean Style must default to off")
    }

    func testPersistsAcrossLaunches() {
        CleanStyleStore(defaults: defaults).setOn(true)
        XCTAssertTrue(CleanStyleStore(defaults: defaults).isOn)
        CleanStyleStore(defaults: defaults).setOn(false)
        XCTAssertFalse(CleanStyleStore(defaults: defaults).isOn)
    }

    // MARK: - Live preference

    func testTheLivePreferenceStartsFromTheStoredValue() {
        CleanStyleStore(defaults: defaults).setOn(true)
        XCTAssertTrue(CleanStyleLive(defaults: defaults).isOn)
    }

    func testSettingTheLivePreferencePersistsIt() {
        let preference = CleanStyleLive(defaults: defaults)
        preference.setOn(true)
        XCTAssertTrue(preference.isOn)
        XCTAssertTrue(CleanStyleStore(defaults: defaults).isOn)
    }

    /// An open editor follows the toggle live: it gets the current state on subscription, then
    /// every change.
    func testTheLivePreferencePublishesTheCurrentStateThenEveryChange() {
        let preference = CleanStyleLive(defaults: defaults)
        var seen: [Bool] = []
        let subscription = preference.changes.sink { seen.append($0) }
        preference.setOn(true)
        preference.setOn(false)
        XCTAssertEqual(seen, [false, true, false])
        subscription.cancel()
    }

    // MARK: - The one rough-or-crisp input

    func testCleanStyleSelectsCrispAndHandDrawnSelectsRough() {
        XCTAssertEqual(RoughStroke.Rendering(cleanStyle: true), .crisp)
        XCTAssertEqual(RoughStroke.Rendering(cleanStyle: false), .rough)
    }
}
