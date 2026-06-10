import Foundation

/// The timestamped default filename Save PNG offers in the native Save panel, e.g.
/// `Znymok 2026-05-27 14.32.08.png` (CONTEXT.md "Save PNG"). Pure and deterministic — the date and
/// time zone are injected so the format is unit-tested without depending on the wall clock.
enum ExportFilename {
    static func png(for date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return "Znymok \(formatter.string(from: date)).png"
    }
}
