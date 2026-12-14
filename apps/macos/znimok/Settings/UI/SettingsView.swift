import AppKit
import SwiftUI

/// Drives the Settings window from `Core` seams (ADR 0004). Holds the launch-at-login toggle
/// state, the crash-reporting opt-out toggle, the Clean Style toggle, the read-only **Screenshot
/// Shortcut** glyphs, and the About text.
@MainActor
final class SettingsViewModel: ObservableObject {
    /// The live launch-at-login state shown by the toggle. Re-read on appear and after any change.
    @Published private(set) var launchAtLoginEnabled: Bool

    /// The current Screenshot Shortcut as glyphs (e.g. `⌘⇧1`). Updated the instant the Shortcut
    /// Recorder commits a new combo.
    @Published private(set) var shortcutGlyphs: String

    /// True while the Shortcut Recorder is listening for the next key press. The row shows a
    /// "Recording…" prompt and the local key monitor is installed.
    @Published private(set) var isRecording = false

    /// Inline hint shown while recording when the last press lacked a qualifying modifier
    /// (`.needsModifier`) — e.g. "Add ⌘, ⌃, or ⌥". `nil` when there's nothing to hint.
    @Published private(set) var recordingHint: String?

    /// Non-blocking warning shown while the current Screenshot Shortcut is a combo macOS also uses
    /// (`.reserved`). Derived from the owner's current value (`ShortcutRecorder.warning(for:)`), never
    /// stored, so it is there on open and after relaunch too. `nil` when the shortcut isn't a known
    /// macOS one. Paired with the Keyboard Settings deep link.
    @Published private(set) var reservedWarning: String?

    /// Whether crash reports are currently being sent to Sentry. Default ON; persisted across launches.
    @Published private(set) var crashReportingEnabled: Bool

    /// Whether **Clean Style** is on (crisp strokes + system font). Default off; persisted across
    /// launches.
    @Published private(set) var cleanStyleEnabled: Bool

    let appName: String
    let versionText: String
    let copyright: String

    /// Raw app + macOS version strings used to prefill the **Bug Report** draft.
    private let shortVersion: String
    private let build: String
    private let macOSVersion: String

    private let launchAtLogin: LaunchAtLoginService
    private let crashReporting: CrashReportingService
    private let autoUpdate: AutoUpdateService
    private let cleanStyle: CleanStyleService

    /// The one owner of the current Screenshot Shortcut. The view model keeps no copy: it reads the
    /// combo from here and hands a committed one back; the owner persists it and the global hotkey
    /// follows the owner's `hotkey` binding, wired by the coordinator (the UI never touches
    /// `Shortcuts` directly).
    private let screenshotShortcut: ScreenshotShortcutService

    /// The **Shortcut Recorder** rules and state (`Shortcuts/Core`). This view model only adapts
    /// events into its inputs and mirrors its state into the published properties above.
    private var recorder = ShortcutRecorder()

    /// The local `NSEvent` key/mouse monitor active only while recording. A *local* monitor (the
    /// Settings window is key) needs no Accessibility permission, unlike the global capture tap.
    private var recordingMonitor: Any?

    init(launchAtLogin: LaunchAtLoginService,
         crashReporting: CrashReportingService,
         autoUpdate: AutoUpdateService,
         cleanStyle: CleanStyleService,
         screenshotShortcut: ScreenshotShortcutService,
         version: AppVersionInfo) {
        self.launchAtLogin = launchAtLogin
        self.crashReporting = crashReporting
        self.autoUpdate = autoUpdate
        self.cleanStyle = cleanStyle
        self.launchAtLoginEnabled = launchAtLogin.isEnabled
        self.crashReportingEnabled = crashReporting.isEnabled
        self.cleanStyleEnabled = cleanStyle.isOn
        self.screenshotShortcut = screenshotShortcut
        let display = Self.display(of: screenshotShortcut.shortcut)
        self.shortcutGlyphs = display.glyphs
        self.reservedWarning = display.warning
        self.appName = version.appName
        self.versionText = version.versionText
        self.copyright = version.copyright
        self.shortVersion = version.shortVersion
        self.build = version.build
        self.macOSVersion = version.macOSVersion
    }

    /// Re-read the real login-item status — called when the window appears so toggling it in System
    /// Settings is reflected without a relaunch.
    func refreshLaunchAtLogin() {
        launchAtLoginEnabled = launchAtLogin.isEnabled
    }

    // MARK: Shortcut Recorder

    /// Clicking the shortcut row toggles recording: start listening for the next combo, or cancel an
    /// in-progress recording (keeping the previous shortcut).
    func toggleRecording() {
        send(.chipClicked)
    }

    /// Cancel any recording and keep the previous shortcut. Called when the Settings window closes.
    func cancelRecording() {
        send(.windowClosed)
    }

    /// Cancel any recording and keep the previous shortcut. Called when the Settings window resigns
    /// key (⌘Tab, a click in another app's window), the same rule the Capture Overlay follows.
    func focusLost() {
        send(.focusLost)
    }

    /// Return to the Cmd+Shift+1 default and apply it immediately. The shortcut can never be cleared,
    /// so Reset is the way back to a known-good combo.
    func resetToDefault() {
        send(.reset)
    }

    /// Open the macOS Keyboard Shortcuts settings pane, where the user can disable Apple's conflicting
    /// shortcut (Znimok can't toggle it programmatically). Paired with the reserved-combo warning.
    func openKeyboardShortcutsSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// Run a user-initiated Auto-Update check. The updater surfaces its own
    /// progress/result UI, bumping the accessory app forward so the prompt appears.
    func checkForUpdates() {
        autoUpdate.checkForUpdates()
    }

    /// Open a prefilled GitHub bug report in the system browser. The URL carries
    /// the `bug` label and a body with the app + macOS version, so the report arrives already triaged.
    /// Works whenever the user is signed into GitHub in their browser; otherwise GitHub prompts a login
    /// and lands them on the same prefilled draft afterward.
    func reportBug() {
        guard let url = BugReport.newIssueURL(appVersion: shortVersion,
                                              build: build,
                                              macOSVersion: macOSVersion) else { return }
        NSWorkspace.shared.open(url)
    }

    /// Translate one event from the recording monitor into a recorder input. Returns `nil` to swallow
    /// the event (so a recorded keystroke or cancelling click never leaks to the app), or the event to
    /// let it through, as the recorder decides.
    private func handle(_ event: NSEvent) -> NSEvent? {
        let input: ShortcutRecorder.Input
        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            input = .clickElsewhere
        case .keyDown:
            let flags = UInt64(event.modifierFlags.rawValue)
            input = .keyDown(keyCode: event.keyCode, modifiers: ShortcutModifiers(rawFlags: flags))
        default:
            return event
        }
        return send(input) ? nil : event
    }

    /// Feed one input to the recorder and apply its output: publish the new state, install or remove
    /// the local monitor, apply any committed shortcut (after the monitor is gone), and tell the owner
    /// whether a recording is in progress, which turns the global hotkey off or on. Returns whether
    /// the triggering event is swallowed.
    @discardableResult
    private func send(_ input: ShortcutRecorder.Input) -> Bool {
        let output = recorder.handle(input)
        recorder = output.next
        isRecording = recorder.isRecording
        recordingHint = recorder.hint
        if recorder.isRecording { installRecordingMonitor() } else { removeRecordingMonitor() }
        if let shortcut = output.commit { apply(shortcut) }
        // After the commit, so the hotkey comes back on already bound to the new combo.
        screenshotShortcut.setRecording(recorder.isRecording)
        return output.swallowed
    }

    /// Make `shortcut` the current one: hand it to the owner (which persists it and passes it on to
    /// the global hotkey) and update the display, re-deriving the warning from the owner's value.
    private func apply(_ shortcut: Shortcut) {
        screenshotShortcut.set(shortcut)
        (shortcutGlyphs, reservedWarning) = Self.display(of: screenshotShortcut.shortcut)
    }

    /// What the chip and the warning line show for the bound `shortcut`.
    private static func display(of shortcut: Shortcut) -> (glyphs: String, warning: String?) {
        (shortcut.glyphs, ShortcutRecorder.warning(for: shortcut))
    }

    /// Install the local key/mouse monitor if it isn't already. A *local* monitor needs no
    /// Accessibility permission.
    private func installRecordingMonitor() {
        guard recordingMonitor == nil else { return }
        recordingMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            self?.handle(event) ?? event
        }
    }

    /// Tear down the local monitor. Idempotent.
    private func removeRecordingMonitor() {
        if let recordingMonitor {
            NSEvent.removeMonitor(recordingMonitor)
        }
        recordingMonitor = nil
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

    /// Persist and apply the crash-reporting preference: starts or stops Sentry as needed.
    func setCrashReporting(_ enabled: Bool) {
        crashReporting.setEnabled(enabled)
        crashReportingEnabled = enabled
    }

    /// Persist the Clean Style preference; the open editor restyles live through the coordinator's
    /// wiring.
    func setCleanStyle(_ enabled: Bool) {
        cleanStyle.setOn(enabled)
        cleanStyleEnabled = enabled
    }
}

/// Znimok's tiny native Settings surface (PRD User Stories 1, 4, 7–12): a read-only Screenshot
/// Shortcut row, a launch-at-login toggle, a divider, and an About block. Compact and fixed-width —
/// the window is non-resizable — matching the "focused utility, not a dashboard" intent.
struct SettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            shortcutRow
            launchAtLoginToggle
            crashReportingToggle
            cleanStyleToggle
            Divider()
            about
        }
        .padding(24)
        .frame(width: 340)
        .onAppear { viewModel.refreshLaunchAtLogin() }
    }

    private var shortcutRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Screenshot Shortcut")
                Spacer(minLength: 16)
                recorderChip
                Button("Reset") { viewModel.resetToDefault() }
                    .controlSize(.small)
                    .help("Reset to ⌘⇧1")
            }
            if let hint = viewModel.recordingHint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let warning = viewModel.reservedWarning {
                VStack(alignment: .leading, spacing: 2) {
                    Text(warning)
                        .font(.caption)
                        .foregroundStyle(Color(nsColor: .systemOrange))
                    Button("Open Keyboard Settings…") { viewModel.openKeyboardShortcutsSettings() }
                        .font(.caption)
                        .buttonStyle(.link)
                }
            }
        }
    }

    /// The clickable shortcut chip: shows the current glyphs, or a "Recording…" prompt while listening
    /// for the next combo. Clicking toggles recording.
    private var recorderChip: some View {
        Button(action: { viewModel.toggleRecording() }) {
            Text(viewModel.isRecording ? "Press a shortcut…" : viewModel.shortcutGlyphs)
                .font(.system(.body, design: .rounded).weight(.medium))
                .foregroundStyle(viewModel.isRecording ? Color.accentColor : Color.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .quaternaryLabelColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(viewModel.isRecording ? Color.accentColor : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    private var launchAtLoginToggle: some View {
        Toggle("Launch Znimok at login", isOn: Binding(
            get: { viewModel.launchAtLoginEnabled },
            set: { viewModel.setLaunchAtLogin($0) }
        ))
    }

    private var crashReportingToggle: some View {
        Toggle("Send crash reports", isOn: Binding(
            get: { viewModel.crashReportingEnabled },
            set: { viewModel.setCrashReporting($0) }
        ))
    }

    /// The one global **Clean Style** switch: crisp strokes and the system font instead of the
    /// hand-drawn look, for every annotation at once (never per annotation or per tool).
    private var cleanStyleToggle: some View {
        Toggle(isOn: Binding(
            get: { viewModel.cleanStyleEnabled },
            set: { viewModel.setCleanStyle($0) }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Clean Style")
                Text("Crisp lines and the system font instead of the hand-drawn look.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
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
            HStack(spacing: 12) {
                Button("Check for Updates…") { viewModel.checkForUpdates() }
                    .buttonStyle(.link)
                Button("Report a Bug…") { viewModel.reportBug() }
                    .buttonStyle(.link)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
