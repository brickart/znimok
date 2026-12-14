import AppKit
import ApplicationServices
import CoreGraphics
import ScreenCaptureKit
import os.log

/// The impure permission shell (ADR 0004): reads the real TCC grant state, opens System Settings
/// panes, runs the capture-probe that detects the macOS "granted but needs relaunch" state, and
/// relaunches the app. Verified by hand-running.
@MainActor
final class PermissionsLive: PermissionsService {
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znimok.app",
                             category: "Permissions")

    func currentGrants() -> PermissionGrants {
        PermissionGrants(
            screenRecording: CGPreflightScreenCaptureAccess(),
            accessibility: AXIsProcessTrusted()
        )
    }

    func openSettings(for permission: RequiredPermission) {
        guard let url = URL(string: permission.settingsURLString) else { return }
        NSWorkspace.shared.open(url)
    }

    /// Attempt a tiny real capture via `SCScreenshotManager` (ADR 0002). When Screen Recording was
    /// just granted but macOS hasn't applied it to this still-running process, the grant flag reads
    /// true yet the capture throws — that's the "granted but needs relaunch" state we report as
    /// `.failed`. A returned image means capture genuinely works (`.succeeded`).
    func probeCapture() async -> CaptureProbe {
        guard CGPreflightScreenCaptureAccess() else { return .notRun }
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: false)
            guard let display = content.displays.first else { return .failed }
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let config = SCStreamConfiguration()
            config.width = 2
            config.height = 2
            _ = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            return .succeeded
        } catch {
            log.notice("Capture-probe failed despite Screen Recording grant — relaunch needed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    /// Launch a fresh Znimok instance, then terminate this one. Used after Screen Recording is
    /// granted but only takes effect on relaunch (PRD User Story 10).
    func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if let error { self.log.error("Relaunch failed: \(error.localizedDescription, privacy: .public)") }
                NSApp.terminate(nil)
            }
        }
    }
}
