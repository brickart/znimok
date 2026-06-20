import AppKit
import SwiftUI

/// Drives the Settings window (internal domain term **MVP Preferences**) from `Core` seams (ADR
/// 0004). Holds the launch-at-login toggle state, the read-only **Screenshot Shortcut** glyphs, and
/// the About text. The toggle reads its value live from `LaunchAtLoginService` — refreshed each time
/// the window appears so it never goes stale against System Settings → Login Items — and a thrown
/// enable/disable reverts the toggle silently (no alert), per the PRD.
@MainActor
final class SettingsViewModel: ObservableObject {
    /// The live launch-at-login state shown by the toggle. Re-read on appear and after any change.
    @Published private(set) var launchAtLoginEnabled: Bool

    /// The current Screenshot Shortcut as glyphs (e.g. `⌘⇧1`). Read-only this slice — the Shortcut
    /// Recorder (Slice 2) makes the row editable.
    let shortcutGlyphs: String

    let appName: String
    let versionText: String
    let copyright: String

    private let launchAtLogin: LaunchAtLoginService

    init(launchAtLogin: LaunchAtLoginService, shortcut: Shortcut, version: AppVersionInfo) {
        self.launchAtLogin = launchAtLogin
        self.launchAtLoginEnabled = launchAtLogin.isEnabled
        self.shortcutGlyphs = shortcut.glyphs
        self.appName = version.appName
        self.versionText = version.versionText
        self.copyright = version.copyright
    }

    /// Re-read the real login-item status — called when the window appears so toggling it in System
    /// Settings is reflected without a relaunch.
    func refreshLaunchAtLogin() {
        launchAtLoginEnabled = launchAtLogin.isEnabled
    }

    /// Apply a toggle change. On success the published state follows the request; on a thrown
    /// register/unregister it snaps back to the real status, reverting the toggle without an alert.
    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try launchAtLogin.enable()
            } else {
                try launchAtLogin.disable()
            }
            launchAtLoginEnabled = enabled
        } catch {
            launchAtLoginEnabled = launchAtLogin.isEnabled
        }
    }
}

/// Znymok's tiny native Settings surface (PRD User Stories 1, 4, 7–12): a read-only Screenshot
/// Shortcut row, a launch-at-login toggle, a divider, and an About block. Compact and fixed-width —
/// the window is non-resizable — matching the "focused utility, not a dashboard" intent.
struct SettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            shortcutRow
            launchAtLoginToggle
            Divider()
            about
        }
        .padding(24)
        .frame(width: 340)
        .onAppear { viewModel.refreshLaunchAtLogin() }
    }

    private var shortcutRow: some View {
        HStack {
            Text("Screenshot Shortcut")
            Spacer(minLength: 16)
            Text(viewModel.shortcutGlyphs)
                .font(.system(.body, design: .rounded).weight(.medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .quaternaryLabelColor))
                )
        }
    }

    private var launchAtLoginToggle: some View {
        Toggle("Launch Znymok at login", isOn: Binding(
            get: { viewModel.launchAtLoginEnabled },
            set: { viewModel.setLaunchAtLogin($0) }
        ))
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(viewModel.appName)
                .font(.headline)
            Text(viewModel.versionText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(viewModel.copyright)
                .font(.footnote)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
