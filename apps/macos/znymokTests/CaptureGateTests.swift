import XCTest

/// Unit tests for the pure `Capture/Core` gate (ADR 0004): permission completeness + in-flight
/// state in, routing decision out. No app launch, no TCC — the same gate both triggers flow
/// through is verified in isolation.
final class CaptureGateTests: XCTestCase {

    func testProceedsWhenPermissionsCompleteAndIdle() {
        XCTAssertEqual(
            CaptureGate.decide(permissionsComplete: true, captureInFlight: false), .proceed)
    }

    func testRoutesToSetupWhenPermissionMissing() {
        XCTAssertEqual(
            CaptureGate.decide(permissionsComplete: false, captureInFlight: false), .routeToSetup)
    }

    func testIgnoresWhenCaptureInFlight() {
        XCTAssertEqual(
            CaptureGate.decide(permissionsComplete: true, captureInFlight: true), .ignore)
    }

    func testInFlightWinsOverMissingPermission() {
        // An in-flight capture drops the trigger regardless of permission state — no overlap, and
        // no spurious Setup window mid-capture.
        XCTAssertEqual(
            CaptureGate.decide(permissionsComplete: false, captureInFlight: true), .ignore)
    }
}
