import XCTest
@testable import Znymok

@MainActor
final class AppShellTests: XCTestCase {
    private final class CaptureSpy: CaptureStarting {
        private(set) var startCount = 0
        func startCapture() { startCount += 1 }
    }

    private final class PreferencesSpy: PreferencesOpening {
        private(set) var openCount = 0
        func openPreferences() { openCount += 1 }
    }

    private final class TerminationSpy: AppTerminating {
        private(set) var terminateCount = 0
        func terminate() { terminateCount += 1 }
    }

    private final class PermissionCheckerStub: PermissionChecking {
        var statuses: [PermissionKind: PermissionStatus]
        init(default defaultStatus: PermissionStatus = .granted) {
            statuses = Dictionary(uniqueKeysWithValues: PermissionKind.allCases.map { ($0, defaultStatus) })
        }
        func status(of kind: PermissionKind) -> PermissionStatus { statuses[kind] ?? .missing }
    }

    private final class PermissionSetupPresenterSpy: PermissionSetupPresenting {
        private(set) var presentCount = 0
        func presentPermissionSetup() { presentCount += 1 }
    }

    private func makeShell(
        checker: PermissionCheckerStub = PermissionCheckerStub()
    ) -> (AppShell, CaptureSpy, PreferencesSpy, TerminationSpy, PermissionSetupPresenterSpy) {
        let capture = CaptureSpy()
        let preferences = PreferencesSpy()
        let termination = TerminationSpy()
        let setup = PermissionSetupPresenterSpy()
        let shell = AppShell(
            capture: capture,
            preferences: preferences,
            termination: termination,
            permissions: checker,
            permissionSetup: setup
        )
        return (shell, capture, preferences, termination, setup)
    }

    func test_newShell_hasNoActiveEditor() {
        let (shell, _, _, _, _) = makeShell()
        XCTAssertNil(shell.activeEditor)
    }

    func test_takeScreenshot_whenPermissionsGranted_routesToCaptureStart() {
        let (shell, capture, _, _, setup) = makeShell()
        shell.takeScreenshot()
        XCTAssertEqual(capture.startCount, 1)
        XCTAssertEqual(setup.presentCount, 0)
    }

    func test_openPreferences_routesToPreferencesAction() {
        let (shell, _, preferences, _, _) = makeShell()
        shell.openPreferences()
        XCTAssertEqual(preferences.openCount, 1)
    }

    func test_quit_terminatesApp() {
        let (shell, _, _, termination, _) = makeShell()
        shell.quit()
        XCTAssertEqual(termination.terminateCount, 1)
    }

    func test_takeScreenshot_doesNotOpenEditorByItself() {
        // Take Screenshot only *starts* Region Capture; the Temporary Editor opens later,
        // only after a successful capture reports back via presentEditor(_:).
        let (shell, _, _, _, _) = makeShell()
        shell.takeScreenshot()
        XCTAssertNil(shell.activeEditor)
    }

    func test_presentEditor_activatesSession() {
        let (shell, _, _, _, _) = makeShell()
        let session = EditorSession()
        shell.presentEditor(session)
        XCTAssertEqual(shell.activeEditor, session)
    }

    func test_presentingSecondEditor_replacesFirst() {
        let (shell, _, _, _, _) = makeShell()
        let first = EditorSession()
        let second = EditorSession()
        shell.presentEditor(first)
        shell.presentEditor(second)
        XCTAssertEqual(shell.activeEditor, second)
        XCTAssertNotEqual(shell.activeEditor, first)
    }

    func test_closeEditor_discardsSession() {
        let (shell, _, _, _, _) = makeShell()
        shell.presentEditor(EditorSession())
        shell.closeEditor()
        XCTAssertNil(shell.activeEditor)
    }

    func test_takeScreenshot_whileEditorActive_preservesExistingEditor() {
        // "Take Screenshot" only *starts* Region Capture. A new capture must replace the
        // current editor only after it succeeds (via presentEditor), so an in-progress or
        // cancelled capture leaves the editor the user is already preparing untouched.
        let (shell, capture, _, _, _) = makeShell()
        let existing = EditorSession()
        shell.presentEditor(existing)
        shell.takeScreenshot()
        XCTAssertEqual(capture.startCount, 1)
        XCTAssertEqual(shell.activeEditor, existing)
    }

    func test_closeEditor_withNoActiveEditor_isSafe() {
        let (shell, _, _, _, _) = makeShell()
        shell.closeEditor()
        XCTAssertNil(shell.activeEditor)
    }

    // MARK: - Permission Setup capture gate

    func test_takeScreenshot_whenAllPermissionsMissing_presentsSetupAndDoesNotStartCapture() {
        let (shell, capture, _, _, setup) = makeShell(checker: PermissionCheckerStub(default: .missing))
        shell.takeScreenshot()
        XCTAssertEqual(setup.presentCount, 1)
        XCTAssertEqual(capture.startCount, 0)
    }

    func test_takeScreenshot_whenAnyPermissionMissing_presentsSetup() {
        let checker = PermissionCheckerStub()
        checker.statuses[.accessibility] = .missing
        let (shell, capture, _, _, setup) = makeShell(checker: checker)
        shell.takeScreenshot()
        XCTAssertEqual(setup.presentCount, 1)
        XCTAssertEqual(capture.startCount, 0)
    }

    func test_takeScreenshot_whilePermissionMissing_doesNotOpenEditor() {
        let (shell, _, _, _, _) = makeShell(checker: PermissionCheckerStub(default: .missing))
        shell.takeScreenshot()
        XCTAssertNil(shell.activeEditor)
    }

    func test_recapture_whilePermissionMissing_presentsSetupEachTime() {
        let (shell, _, _, _, setup) = makeShell(checker: PermissionCheckerStub(default: .missing))
        shell.takeScreenshot()
        shell.takeScreenshot()
        XCTAssertEqual(setup.presentCount, 2)
    }
}
