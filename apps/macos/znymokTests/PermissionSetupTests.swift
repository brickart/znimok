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

    func testTitleReadyWhenAllGranted() {
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true))
        XCTAssertEqual(state.title, .ready)
        XCTAssertTrue(state.isComplete)
    }

    // MARK: Show-window decision

    func testShouldPresentWhenAnyPermissionMissing() {
        XCTAssertTrue(PermissionSetupState(grants: .none).shouldPresent)
        XCTAssertTrue(
            PermissionSetupState(grants: PermissionGrants(screenRecording: true, accessibility: false)).shouldPresent)
    }

    func testShouldNotPresentWhenAllGranted() {
        let state = PermissionSetupState(
            grants: PermissionGrants(screenRecording: true, accessibility: true))
        XCTAssertFalse(state.shouldPresent)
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
