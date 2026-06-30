import Foundation

/// Pure builder for the **Bug Report** action (CONTEXT: Bug Report): turns the app and macOS version
/// into a GitHub new-issue URL for the project's issue tracker, prefilled with a body and the `bug`
/// label so a friend's report lands already actionable rather than as loose email. Foundation-only,
/// so it's unit-tested without launching the app (ADR 0004); the Settings UI just opens the URL in
/// the system browser via `NSWorkspace`.
enum BugReport {
    /// The project's issue tracker, `owner/repo` — where `Report a Bug…` files the draft.
    static let repository = "brickart/znymok"

    /// Build the GitHub new-issue URL: the `bug` label preselected and a body prefilled with the app
    /// version (`CFBundleShortVersionString` + `CFBundleVersion`) and the macOS version, under a short
    /// prompt for the reporter. Returns `nil` only if the inputs can't form a valid URL.
    static func newIssueURL(appVersion: String,
                            build: String,
                            macOSVersion: String,
                            repository: String = repository) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "github.com"
        components.path = "/\(repository)/issues/new"
        components.queryItems = [
            URLQueryItem(name: "labels", value: "bug"),
            URLQueryItem(name: "body", value: body(appVersion: appVersion, build: build, macOSVersion: macOSVersion)),
        ]
        return components.url
    }

    /// The prefilled issue body: a one-line prompt the reporter overwrites, then an environment block
    /// the developer can triage from. Markdown so the version lines render as a list in GitHub.
    private static func body(appVersion: String, build: String, macOSVersion: String) -> String {
        """
        <!-- Describe the bug: what happened, what you expected, and the steps to reproduce. -->


        ---
        - **App version:** \(appVersion) (\(build))
        - **macOS:** \(macOSVersion)
        """
    }
}
