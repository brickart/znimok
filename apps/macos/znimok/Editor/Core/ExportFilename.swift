import Foundation

/// The timestamped default filename Save As offers in the native Save panel, e.g.
/// `Znimok 2026-05-27 14.32.08.png`. Pure and deterministic — the date and
/// time zone are injected so the format is unit-tested without depending on the wall clock.
enum ExportFilename {
    static func png(for date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return "Znimok \(formatter.string(from: date)).png"
    }
}
