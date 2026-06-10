import XCTest

/// Unit tests for `ExportFilename`: the timestamped default Save PNG name (CONTEXT.md "Save PNG").
/// The date and time zone are injected so the format is verified without touching the wall clock.
final class ExportFilenameTests: XCTestCase {

    func testPNGNameUsesTimestampedFormat() {
        var components = DateComponents()
        components.year = 2026
        components.month = 5
        components.day = 27
        components.hour = 14
        components.minute = 32
        components.second = 8
        components.timeZone = TimeZone(identifier: "UTC")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: components)!

        let name = ExportFilename.png(for: date, timeZone: TimeZone(identifier: "UTC")!)

        XCTAssertEqual(name, "Znymok 2026-05-27 14.32.08.png")
    }

    func testPNGNameZeroPadsSingleDigitFields() {
        var components = DateComponents()
        components.year = 2026
        components.month = 1
        components.day = 3
        components.hour = 9
        components.minute = 5
        components.second = 1
        components.timeZone = TimeZone(identifier: "UTC")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: components)!

        let name = ExportFilename.png(for: date, timeZone: TimeZone(identifier: "UTC")!)

        XCTAssertEqual(name, "Znymok 2026-01-03 09.05.01.png")
    }
}
