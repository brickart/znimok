import XCTest

/// Tests for the pure `BugReport` URL builder (Settings/Core, ADR 0004) — the Bug Report action's
/// GitHub new-issue link. No NSWorkspace, no app launch: the builder turns the app + OS version into
/// a prefilled, `bug`-labelled new-issue URL so a friend's report arrives already triaged.
final class BugReportTests: XCTestCase {

    /// Decode a built URL's query into a name→value map so tests assert on the *decoded* body and
    /// label rather than the percent-encoded string.
    private func queryItems(_ url: URL?) -> [String: String] {
        guard let url, let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return [:]
        }
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, last in last })
    }

    func testTargetsRepositoryNewIssueEndpoint() throws {
        let url = try XCTUnwrap(BugReport.newIssueURL(appVersion: "0.1.0", build: "12", macOSVersion: "14.5"))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "https")
        XCTAssertEqual(components.host, "github.com")
        XCTAssertEqual(components.path, "/brickart/znimok/issues/new")
    }

    func testAppliesBugLabel() {
        let label = queryItems(BugReport.newIssueURL(appVersion: "0.1.0", build: "12", macOSVersion: "14.5"))["labels"]
        XCTAssertEqual(label, "bug")
    }

    func testBodyCarriesAppVersionAndBuild() {
        let body = queryItems(BugReport.newIssueURL(appVersion: "0.1.0", build: "12", macOSVersion: "14.5"))["body"] ?? ""
        XCTAssertTrue(body.contains("0.1.0 (12)"), "body must carry the app version + build; got: \(body)")
    }

    func testBodyCarriesMacOSVersion() {
        let body = queryItems(BugReport.newIssueURL(appVersion: "0.1.0", build: "12", macOSVersion: "14.5"))["body"] ?? ""
        XCTAssertTrue(body.contains("14.5"), "body must carry the macOS version; got: \(body)")
    }

    func testEncodesBodyWhitespaceSoTheURLStaysValid() throws {
        // The body has spaces and newlines; a valid URL must percent-encode them rather than leave
        // raw whitespace that would truncate the query in a browser.
        let url = try XCTUnwrap(BugReport.newIssueURL(appVersion: "0.1.0", build: "12", macOSVersion: "14.5"))
        XCTAssertFalse(url.absoluteString.contains(" "), "raw spaces leak past encoding: \(url.absoluteString)")
        XCTAssertFalse(url.absoluteString.contains("\n"), "raw newlines leak past encoding: \(url.absoluteString)")
    }

    func testRespectsCustomRepository() throws {
        let url = try XCTUnwrap(
            BugReport.newIssueURL(appVersion: "1.0", build: "1", macOSVersion: "15.0", repository: "octocat/hello")
        )
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.path, "/octocat/hello/issues/new")
    }
}
