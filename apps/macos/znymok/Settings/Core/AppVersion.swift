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

    /// "major.minor" — or "major.minor.patch" when the patch is non-zero — for the **Bug Report**
    /// environment block (`14.5`, `14.5.1`). A zero patch is dropped because macOS itself omits it.
    static func macOSVersionString(major: Int, minor: Int, patch: Int) -> String {
        patch == 0 ? "\(major).\(minor)" : "\(major).\(minor).\(patch)"
    }
}

/// The About block's text, read from a bundle at the seam (default `.main`) and formatted through the
/// pure `AppVersion`. Foundation-only so it stays in `Core` (ADR 0004); the UI just renders the
/// strings. A missing key falls back to an em dash so the window never shows an empty version line.
struct AppVersionInfo {
    let appName: String
    let versionText: String
    let copyright: String

    /// The raw `CFBundleShortVersionString` and `CFBundleVersion`, kept alongside the formatted
    /// `versionText` so the **Bug Report** body can carry them (CONTEXT: Bug Report).
    let shortVersion: String
    let build: String

    /// The host macOS version (e.g. `14.5`), read from `ProcessInfo` at this seam so the pure
    /// `BugReport` builder stays Foundation-only and testable (ADR 0004).
    let macOSVersion: String

    init(bundle: Bundle = .main, processInfo: ProcessInfo = .processInfo) {
        let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        appName = name ?? "Znymok"

        let short = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        self.shortVersion = short
        self.build = build
        versionText = AppVersion.displayString(shortVersion: short, build: build)

        let os = processInfo.operatingSystemVersion
        macOSVersion = AppVersion.macOSVersionString(major: os.majorVersion,
                                                     minor: os.minorVersion,
                                                     patch: os.patchVersion)

        copyright = "© 2026"
    }
}
