import Foundation

/// Pure formatter mapping the bundle's short-version + build to the display string shown in the
/// Settings **About** block (ADR 0004 — kept free of `Bundle` so it's unit-tested without launching
/// the app). `AppVersionInfo` reads the real values at the seam and feeds this formatter.
enum AppVersion {
    /// "Version X.Y.Z (build)" — e.g. `displayString(shortVersion: "0.1.0", build: "12")` →
    /// `"Version 0.1.0 (12)"`.
    static func displayString(shortVersion: String, build: String) -> String {
        "Version \(shortVersion) (\(build))"
    }
}

/// The About block's text, read from a bundle at the seam (default `.main`) and formatted through the
/// pure `AppVersion`. Foundation-only so it stays in `Core` (ADR 0004); the UI just renders the
/// strings. A missing key falls back to an em dash so the window never shows an empty version line.
struct AppVersionInfo {
    let appName: String
    let versionText: String
    let copyright: String

    init(bundle: Bundle = .main) {
        let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        appName = name ?? "Znymok"

        let short = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        versionText = AppVersion.displayString(shortVersion: short, build: build)

        copyright = "© 2026"
    }
}
