import AppKit
import Sparkle
import os.log

/// The impure **Auto-Update** shell (ADR 0004, ADR 0011): wraps Sparkle's
/// `SPUStandardUpdaterController` and bridges its user driver into the accessory app's activation
/// policy.
///
/// Configuration is declarative in `Info.plist` (mirroring how `SUPublicEDKey` already lives
/// there): `SUFeedURL` points at the Znymok-owned feed, `SUEnableAutomaticChecks` turns on
/// background checks *and* suppresses Sparkle's first-run "may we check?" consent prompt (the
/// developer has decided for the beta), `SUAutomaticallyUpdate` downloads new versions in the
/// background, and `SUScheduledCheckInterval` sets the ~daily cadence. The updater is created with
/// `startingUpdater: false` so `start()` (called once from the coordinator) kicks off the first
/// check-on-launch.
///
/// Because Znymok is `LSUIElement`/`.accessory`, Sparkle's update window or "Restart to update"
/// prompt can fail to surface. This type is the updater's `SPUStandardUserDriverDelegate`: it
/// bumps the app to `.regular` and activates while update UI is showing, then restores the resting
/// policy when the session ends. The bump/restore bookkeeping is the pure `UpdateActivation`.
@MainActor
final class AutoUpdateLive: NSObject, AutoUpdateService, SPUStandardUserDriverDelegate {
    private var controller: SPUStandardUpdaterController!
    private var activation = UpdateActivation()
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "AutoUpdate")

    override init() {
        super.init()
        // Construct without starting so the user-driver delegate (self) is wired before the first
        // scheduled check; `start()` then begins checking. Feed URL, key, auto-download, and
        // cadence all come from Info.plist.
        controller = SPUStandardUpdaterController(startingUpdater: false,
                                                  updaterDelegate: nil,
                                                  userDriverDelegate: self)
    }

    /// Begin background update checking (daily scheduled checks + check-on-launch).
    func start() {
        controller.startUpdater()
    }

    /// Run a user-initiated check — the "Check for Updates…" action in the Settings Window.
    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }

    // MARK: SPUStandardUserDriverDelegate

    /// Sparkle is about to show an update (the background-downloaded "Install and Relaunch" prompt,
    /// or a check result). We let Sparkle's standard user driver own the presentation — leaving
    /// `supportsGentleScheduledUpdateReminders` off so `handleShowingUpdate` is always true — and do
    /// only our job: bump the accessory app to `.regular` and bring it forward so the prompt
    /// actually surfaces.
    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool,
                                                   forUpdate update: SUAppcastItem,
                                                   state: SPUUserUpdateState) {
        bumpForUpdateUI()
    }

    /// About to show a modal alert (e.g. the "you're up to date" result of a manual check). Bump so
    /// it surfaces from the accessory app.
    func standardUserDriverWillShowModalAlert() {
        bumpForUpdateUI()
    }

    /// The update session is over (user dismissed, deferred, or chose to restart). Restore the
    /// resting activation policy so the Dock icon returns to its at-rest state.
    func standardUserDriverWillFinishUpdateSession() {
        restoreAfterUpdateUI()
    }

    private func bumpForUpdateUI() {
        if let policy = activation.beginShowing(current: NSApp.activationPolicy()) {
            NSApp.setActivationPolicy(policy)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func restoreAfterUpdateUI() {
        if let policy = activation.endShowing() {
            NSApp.setActivationPolicy(policy)
        }
    }
}
