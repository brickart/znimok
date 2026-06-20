import XCTest

/// Unit tests for the pure `Settings/Core` `AppVersion` formatter (ADR 0004): short-version + build
/// in, the About-block display string out. No bundle, no app launch.
final class AppVersionTests: XCTestCase {

    func testDisplayStringCombinesShortVersionAndBuild() {
        XCTAssertEqual(AppVersion.displayString(shortVersion: "0.1.0", build: "12"), "Version 0.1.0 (12)")
    }

    func testDisplayStringWithMultiDigitBuild() {
        XCTAssertEqual(AppVersion.displayString(shortVersion: "1.2.3", build: "100"), "Version 1.2.3 (100)")
    }

    func testDisplayStringWrapsBuildInParentheses() {
        XCTAssertEqual(AppVersion.displayString(shortVersion: "2.0", build: "5"), "Version 2.0 (5)")
    }
}
