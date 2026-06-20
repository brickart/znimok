import Foundation
import ServiceManagement
import os.log

/// The impure launch-at-login shell (ADR 0004): `SMAppService.mainApp`, the modern login-item API
/// that's clean on the macOS 14+ floor (ADR 0005) — no helper bundle, no deprecated
/// `SMLoginItemSetEnabled`. `enable()`/`disable()` map to `register()`/`unregister()`; `isEnabled`
/// reads the live `.status` so the toggle reflects changes made directly in System Settings → Login
/// Items. A thrown register/unregister is logged and re-thrown for the view model to revert the
/// toggle silently. Not unit-tested — exercised by hand-running, like the `CGEventTap`.
@MainActor
final class LaunchAtLoginLive: LaunchAtLoginService {
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "LaunchAtLogin")

    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func enable() throws {
        do {
            try SMAppService.mainApp.register()
        } catch {
            log.error("Launch-at-login register failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    func disable() throws {
        do {
            try SMAppService.mainApp.unregister()
        } catch {
            log.error("Launch-at-login unregister failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }
}
