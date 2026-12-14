import XCTest

/// Tests for `CrashReportingStore` — the pure `Core` persistence layer (ADR 0004).
/// Uses an isolated `UserDefaults` suite so each test starts clean without touching real prefs.
final class CrashReportingTests: XCTestCase {
    private let suiteName = "com.znimok.test.crashReportingStore"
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

    func testDefaultsToEnabled() {
        let store = CrashReportingStore(defaults: defaults)
        XCTAssertTrue(store.isEnabled, "First launch must default to ON (Crash Reporting)")
    }

    func testPersistsDisabled() {
        let store = CrashReportingStore(defaults: defaults)
        store.setEnabled(false)
        let store2 = CrashReportingStore(defaults: defaults)
        XCTAssertFalse(store2.isEnabled)
    }

    func testPersistsReEnabled() {
        let store = CrashReportingStore(defaults: defaults)
        store.setEnabled(false)
        store.setEnabled(true)
        let store2 = CrashReportingStore(defaults: defaults)
        XCTAssertTrue(store2.isEnabled)
    }
}
