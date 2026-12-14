import Foundation

/// A macOS permission Znimok must hold before it can capture and bind its global hotkey.
/// Layer 1 requires exactly two (ADR 0005): Screen Recording (to capture the screen) and
/// Accessibility (for the Cmd+Shift+1 CGEventTap that captures the hotkey session-wide).
enum RequiredPermission: CaseIterable {
    case screenRecording
    case accessibility
}

/// Live grant state for the permissions Znimok requires, as plain booleans so the Permission
/// Setup state machine stays pure (no TCC/AppKit). `PermissionsLive` fills these from
/// `CGPreflightScreenCaptureAccess()` / `AXIsProcessTrusted()`.
struct PermissionGrants: Equatable {
    let screenRecording: Bool
    let accessibility: Bool

    /// Nothing granted yet — the fresh first-run state.
    static let none = PermissionGrants(screenRecording: false, accessibility: false)

    /// Grant flag for one required permission.
    func isGranted(_ permission: RequiredPermission) -> Bool {
        switch permission {
        case .screenRecording: return screenRecording
        case .accessibility: return accessibility
        }
    }
}

/// Display state of a single Permission Setup row.
enum PermissionRowState: Equatable {
    /// Not yet granted — the row shows its action button.
    case needsAction
    /// Granted — the row shows its completed checkmark.
    case granted

    init(granted: Bool) {
        self = granted ? .granted : .needsAction
    }
}

/// Result of the screen-capture probe — a tiny real capture attempt (`SCScreenshotManager`,
/// ADR 0002) that distinguishes a Screen Recording grant which actually captures from one that
/// reads granted but won't capture until Znimok relaunches (the macOS "granted but needs relaunch"
/// gotcha). Fed into the pure state machine as a plain value so the Relaunch decision stays
/// unit-testable without ScreenCaptureKit. `PermissionsLive` runs the real probe.
enum CaptureProbe: Equatable {
    /// Not attempted — Screen Recording isn't granted yet, or the probe hasn't run.
    case notRun
    /// A tiny capture succeeded — Screen Recording is truly usable.
    case succeeded
    /// The grant flag reads true but the capture failed — Znimok must relaunch to use it.
    case failed
}

/// Headline state of the Permission Setup window.
enum SetupTitle: Equatable {
    /// One or more permissions are missing — the window invites the user to grant them.
    case needsPermissions
    /// Every required permission is granted — the window shows the completed "Znimok is ready"
    /// state and auto-closes.
    case ready
}

/// The complete Permission Setup view state, derived purely from the current permission grants
/// (ADR 0004). Pure — no AppKit/TCC — so the state→view mapping (per-row states, the title state,
/// and the show-window decision) is unit-tested without launching the app. `PermissionsUI` renders
/// it; `AppCoordinator` uses `shouldPresent` to decide when the window appears.
struct PermissionSetupState: Equatable {
    let screenRecording: PermissionRowState
    let accessibility: PermissionRowState
    let title: SetupTitle
    /// True in the "granted but needs relaunch" state — Screen Recording reads granted yet the
    /// capture-probe failed. Drives Znimok's own Relaunch popup (PRD User Stories 10–11). The
    /// screen-recording row still reads `.granted` (the system flag is on); the relaunch nuance is
    /// carried by the popup, not by reverting the row.
    let shouldRelaunch: Bool

    init(grants: PermissionGrants, captureProbe: CaptureProbe = .notRun) {
        self.screenRecording = PermissionRowState(granted: grants.screenRecording)
        self.accessibility = PermissionRowState(granted: grants.accessibility)
        // Screen Recording only counts as usable once a real capture succeeds: a granted flag whose
        // probe failed (or hasn't run) needs a relaunch first, so it does not reach "ready".
        let screenRecordingUsable = grants.screenRecording && captureProbe == .succeeded
        self.title = (screenRecordingUsable && grants.accessibility) ? .ready : .needsPermissions
        self.shouldRelaunch = grants.screenRecording && captureProbe == .failed
    }

    /// Row state for one required permission.
    func rowState(for permission: RequiredPermission) -> PermissionRowState {
        switch permission {
        case .screenRecording: return screenRecording
        case .accessibility: return accessibility
        }
    }

    /// True once every required permission is granted; drives the "Znimok is ready" completed
    /// state and the ~1.2–1.5s auto-close.
    var isComplete: Bool { title == .ready }

    /// Whether the Setup window should auto-present: only when a permission is missing. When
    /// everything is already granted there is nothing to set up, so the window stays closed.
    var shouldPresent: Bool { !isComplete }
}

extension RequiredPermission {
    /// The `x-apple.systempreferences:` URL that opens this permission's exact System Settings
    /// pane (Privacy & Security). `PermissionsLive` opens it with `NSWorkspace`; kept here as pure
    /// data so the deep-link mapping is unit-tested.
    var settingsURLString: String {
        switch self {
        case .screenRecording:
            return "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        case .accessibility:
            return "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        }
    }
}

/// How long the completed "Znimok is ready" state stays up before the window auto-closes. The PRD
/// calls for ~1.2–1.5s; the Done button closes immediately. Owned by Core so the timing is one
/// documented value (the UI starts the actual timer).
let permissionSetupAutoCloseDelay: TimeInterval = 1.4

/// How often the open window re-reads grants so the rows track System Settings without the window
/// needing focus. Kept short enough to feel live but light on a couple of TCC reads per tick. Owned
/// by Core so the cadence is one documented value (the UI runs the actual timer).
let permissionSetupPollInterval: TimeInterval = 1.0

/// What the app needs from the impure permission layer, expressed without AppKit/TCC so features
/// depend only on this `Core` protocol (ADR 0004). `PermissionsLive` is the real implementation;
/// previews and tests can substitute a stub. Reads grants on demand, opens Settings panes, runs the
/// capture-probe that detects the "granted but needs relaunch" state, and relaunches the app.
@MainActor
protocol PermissionsService: AnyObject {
    /// The current grant state, read fresh from the system.
    func currentGrants() -> PermissionGrants
    /// Open the System Settings pane for a permission so the user can grant it.
    func openSettings(for permission: RequiredPermission)
    /// Attempt a tiny real screen capture (ADR 0002) to tell a working Screen Recording grant from
    /// one that reads granted but won't capture until relaunch. Only meaningful once the grant flag
    /// is already true; otherwise returns `.notRun`.
    func probeCapture() async -> CaptureProbe
    /// Quit and relaunch Znimok to apply a Screen Recording grant that only takes effect after a
    /// relaunch (PRD User Story 10).
    func relaunch()
}
