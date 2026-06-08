import XCTest

/// Unit tests for the pure `Permissions/Core` state machine (ADR 0004): each grant combination
/// maps to the right per-row states, the right title state, and the right show-window decision,
/// and each permission deep-links to the correct System Settings pane. No app launch, no TCC,
/// no AppKit — inputs (grant flags) in, view state out.
final class PermissionSetupTests: XCTestCase {

    // MARK: Per-row state

    func testRowIsNeedsActionWhenNotGranted() {
        XCTAssertEqual(PermissionRowState(granted: false), .needsAction)
    }

    func testRowIsGrantedWhenGranted() {
        XCTAssertEqual(PermissionRowState(granted: true), .granted)
    }

    func testNeitherGrantedShowsBothRowsNeedingAction() {
        let state = PermissionSetupState(grants: .none)
        XCTAssertEqual(state.screenRecording, .needsAction)
        XCTAssertEqual(state.accessibility, .needsAction)
    }

    func testEachRowReflectsItsOwnGrantIndependently() {
        let screenOnly = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: false))
        XCTAssertEqual(screenOnly.rowState(for: .screenRecording), .granted)
        XCTAssertEqual(screenOnly.rowState(for: .accessibility), .needsAction)

        let accessibilityOnly = PermissionSetupState(
            grants: PermissionGrants(screenRecording: false, accessibility: true))
        XCTAssertEqual(accessibilityOnly.rowState(for: .screenRecording), .needsAction)
        XCTAssertEqual(accessibilityOnly.rowState(for: .accessibility), .granted)
    }

    // MARK: Title state

    func testTitleNeedsPermissionsWhileAnyMissing() {
        XCTAssertEqual(PermissionSetupState(grants: .none).title, .needsPermissions)
        XCTAssertEqual(
            PermissionSetupState(grants: PermissionGrants(screenRecording: true, accessibility: false)).title,
            .needsPermissions)
        XCTAssertEqual(
            PermissionSetupState(grants: PermissionGrants(screenRecording: false, accessibility: true)).title,
            .needsPermissions)
    }

    func testTitleReadyWhenAllGrantedAndProbeSucceeded() {
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true),
            captureProbe: .succeeded)
        XCTAssertEqual(state.title, .ready)
        XCTAssertTrue(state.isComplete)
    }

    func testNotReadyWhileScreenRecordingProbeHasNotConfirmedCapture() {
        // Grant flags read true but the probe hasn't confirmed a real capture works yet — Znymok
        // must not declare itself ready (and auto-close) until capture is proven.
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true),
            captureProbe: .notRun)
        XCTAssertEqual(state.title, .needsPermissions)
        XCTAssertFalse(state.isComplete)
    }

    func testNotReadyWhenScreenRecordingGrantedButProbeFailed() {
        // The "granted but needs relaunch" state: the flag is granted but capture fails, so the
        // window stays in its needs-permissions state and drives the Relaunch popup instead.
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true),
            captureProbe: .failed)
        XCTAssertEqual(state.title, .needsPermissions)
        XCTAssertFalse(state.isComplete)
    }

    // MARK: Show-window decision

    func testShouldPresentWhenAnyPermissionMissing() {
        XCTAssertTrue(PermissionSetupState(grants: .none).shouldPresent)
        XCTAssertTrue(
            PermissionSetupState(grants: PermissionGrants(screenRecording: true, accessibility: false)).shouldPresent)
    }

    func testShouldNotPresentWhenAllGrantedAndCaptureWorks() {
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true),
            captureProbe: .succeeded)
        XCTAssertFalse(state.shouldPresent)
    }

    func testShouldPresentWhenScreenRecordingGrantedButProbeFailed() {
        // Even with both grant flags true, a failed probe means capture won't work until relaunch,
        // so the setup window must present to surface the Relaunch popup.
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true),
            captureProbe: .failed)
        XCTAssertTrue(state.shouldPresent)
    }

    // MARK: Relaunch decision (capture-probe)

    func testShouldRelaunchWhenScreenRecordingGrantedButProbeFailed() {
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: false),
            captureProbe: .failed)
        XCTAssertTrue(state.shouldRelaunch)
    }

    func testShouldNotRelaunchWhenProbeSucceeded() {
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true),
            captureProbe: .succeeded)
        XCTAssertFalse(state.shouldRelaunch)
    }

    func testShouldNotRelaunchBeforeProbeRuns() {
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: false),
            captureProbe: .notRun)
        XCTAssertFalse(state.shouldRelaunch)
    }

    func testShouldNotRelaunchWhenScreenRecordingNotGranted() {
        // A failed probe is meaningless without the grant flag — no relaunch is offered.
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: false, accessibility: false),
            captureProbe: .failed)
        XCTAssertFalse(state.shouldRelaunch)
    }

    func testScreenRecordingRowStillReadsGrantedWhenProbeFailed() {
        // The system flag is granted, so the row shows its check; the relaunch nuance is carried
        // by the popup, not by reverting the row to needs-action.
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: false),
            captureProbe: .failed)
        XCTAssertEqual(state.rowState(for: .screenRecording), .granted)
    }

    // MARK: Deep-links

    func testScreenRecordingDeepLinkOpensScreenCapturePane() {
        XCTAssertEqual(
            RequiredPermission.screenRecording.settingsURLString,
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
    }

    func testAccessibilityDeepLinkOpensAccessibilityPane() {
        XCTAssertEqual(
            RequiredPermission.accessibility.settingsURLString,
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func testEveryRequiredPermissionHasAValidSettingsURL() {
        for permission in RequiredPermission.allCases {
            XCTAssertNotNil(URL(string: permission.settingsURLString),
                            "\(permission) settings URL must parse")
        }
    }

    // MARK: Auto-close timing

    func testAutoCloseDelayMatchesPRDRange() {
        XCTAssertGreaterThanOrEqual(permissionSetupAutoCloseDelay, 1.2)
        XCTAssertLessThanOrEqual(permissionSetupAutoCloseDelay, 1.5)
    }

    // MARK: Live sync poll

    func testPollIntervalIsLiveButLight() {
        XCTAssertGreaterThan(permissionSetupPollInterval, 0)
        XCTAssertLessThanOrEqual(permissionSetupPollInterval, 2.0)
    }
}
