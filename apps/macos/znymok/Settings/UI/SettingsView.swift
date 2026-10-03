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

    /// Non-blocking warning shown after committing a combo macOS also uses (`.reserved`). `nil` when
    /// the current shortcut isn't a known macOS one. Paired with the Keyboard Settings deep link.
    @Published private(set) var reservedWarning: String?

    /// Whether crash reports are currently being sent to Sentry. Default ON; persisted across launches.
    @Published private(set) var crashReportingEnabled: Bool

    /// Whether **Clean Style** is on (crisp strokes + system font). Default off; persisted across launches.
    @Published private(set) var cleanStyleEnabled: Bool

    let appName: String
    let versionText: String
    let copyright: String

    /// Raw app + macOS version strings used to prefill the **Bug Report** draft (CONTEXT: Bug Report).
    private let shortVersion: String
    private let build: String
    private let macOSVersion: String

    private let launchAtLogin: LaunchAtLoginService
    private let crashReporting: CrashReportingService
    private let autoUpdate: AutoUpdateService
    private let cleanStyle: CleanStylePreference

    /// The shortcut currently in effect. Held so Reset and recording start from the right place; the
    /// glyph string mirrors it for display.
    private var currentShortcut: Shortcut

    /// Reports a committed shortcut up to the composition root (the coordinator), which persists it and
    /// live-restarts the hotkey. The UI never touches `Shortcuts` directly (PRD: coordinator mediates).
    private let onShortcutChange: (Shortcut) -> Void

    /// The local `NSEvent` key/mouse monitor active only while recording. A *local* monitor (the
    /// Settings window is key) needs no Accessibility permission, unlike the global capture tap.
    private var recordingMonitor: Any?

    init(launchAtLogin: LaunchAtLoginService,
         crashReporting: CrashReportingService,
         autoUpdate: AutoUpdateService,
         cleanStyle: CleanStylePreference,
         shortcut: Shortcut,
         version: AppVersionInfo,
         onShortcutChange: @escaping (Shortcut) -> Void = { _ in }) {
        self.launchAtLogin = launchAtLogin
        self.crashReporting = crashReporting
        self.autoUpdate = autoUpdate
        self.cleanStyle = cleanStyle
        self.launchAtLoginEnabled = launchAtLogin.isEnabled
        self.crashReportingEnabled = crashReporting.isEnabled
        self.cleanStyleEnabled = cleanStyle.isOn
        self.currentShortcut = shortcut
        self.shortcutGlyphs = shortcut.glyphs
        self.onShortcutChange = onShortcutChange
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
        if isRecording { cancelRecording() } else { startRecording() }
    }

    /// Enter the "Recording… press a shortcut" state and install the local key monitor.
    func startRecording() {
        guard !isRecording else { return }
        isRecording = true
        recordingHint = nil
        recordingMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            self?.handle(event) ?? event
        }
    }

    /// Cancel recording and keep the previous shortcut (Escape or clicking away).
    func cancelRecording() {
        stopRecording()
    }

    /// Return to the Cmd+Shift+1 default and apply it immediately. The shortcut can never be cleared,
    /// so Reset is the way back to a known-good combo.
    func resetToDefault() {
        stopRecording()
        apply(.captureDefault, warning: nil)
    }

    /// Open the macOS Keyboard Shortcuts settings pane, where the user can disable Apple's conflicting
    /// shortcut (Znymok can't toggle it programmatically). Paired with the reserved-combo warning.
    func openKeyboardShortcutsSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// Run a user-initiated Auto-Update check (CONTEXT: Auto-Update). The updater surfaces its own
    /// progress/result UI, bumping the accessory app forward so the prompt appears.
    func checkForUpdates() {
        autoUpdate.checkForUpdates()
    }

    /// Open a prefilled GitHub bug report in the system browser (CONTEXT: Bug Report). The URL carries
    /// the `bug` label and a body with the app + macOS version, so the report arrives already triaged.
    /// Works whenever the user is signed into GitHub in their browser; otherwise GitHub prompts a login
    /// and lands them on the same prefilled draft afterward.
    func reportBug() {
        guard let url = BugReport.newIssueURL(appVersion: shortVersion,
                                              build: build,
                                              macOSVersion: macOSVersion) else { return }
        NSWorkspace.shared.open(url)
    }

    /// Handle one event from the recording monitor. Returns `nil` to swallow the event (so a recorded
    /// keystroke never leaks to the app), or the event to let it through.
    private func handle(_ event: NSEvent) -> NSEvent? {
        guard isRecording else { return event }

        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            // Clicking anywhere cancels and keeps the previous shortcut. The click is consumed so it
            // only cancels — it doesn't also re-toggle the row or hit another control mid-recording.
            cancelRecording()
            return nil
        case .keyDown:
            return handleKeyDown(keyCode: event.keyCode,
                                 modifiers: ShortcutModifiers(event.modifierFlags))
        default:
            return event
        }
    }

    /// The recording decision for one key-down: Escape cancels; otherwise the pure `ShortcutValidation`
    /// decides commit / keep-recording / commit-with-warning.
    private func handleKeyDown(keyCode: UInt16, modifiers: ShortcutModifiers) -> NSEvent? {
        if keyCode == 0x35 {   // Escape
            cancelRecording()
            return nil
        }

        switch ShortcutValidation.validate(keyCode: keyCode, modifiers: modifiers) {
        case .needsModifier:
            recordingHint = "Add ⌘, ⌃, or ⌥"
            return nil   // stay in recording mode
        case .valid:
            commit(Shortcut(keyCode: keyCode, modifiers: modifiers), warning: nil)
            return nil
        case .reserved(let name):
            let combo = Shortcut(keyCode: keyCode, modifiers: modifiers)
            commit(combo, warning: "\(combo.glyphs) is also used by \(name).")
            return nil
        }
    }

    /// Stop recording, then apply the chosen combo (so the monitor is gone before we mutate state).
    private func commit(_ shortcut: Shortcut, warning: String?) {
        stopRecording()
        apply(shortcut, warning: warning)
    }

    /// Make `shortcut` the current one: update the display, surface any warning, and report it up so
    /// the coordinator persists and live-applies it.
    private func apply(_ shortcut: Shortcut, warning: String?) {
        currentShortcut = shortcut
        shortcutGlyphs = shortcut.glyphs
        reservedWarning = warning
        onShortcutChange(shortcut)
    }

    /// Leave recording mode and tear down the local monitor. Idempotent.
    private func stopRecording() {
        isRecording = false
        recordingHint = nil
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

    /// Persist the Clean Style preference; every open editor restyles live through the shared
    /// `CleanStylePreference`.
    func setCleanStyle(_ enabled: Bool) {
        cleanStyle.set(enabled)
        cleanStyleEnabled = enabled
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
        Toggle("Launch Znymok at login", isOn: Binding(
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

private extension ShortcutModifiers {
    /// Map AppKit's `NSEvent.ModifierFlags` (from the local recording monitor) to the pure `Core` set,
    /// keeping only the four modifiers a shortcut can use so incidental flags (Caps Lock, Fn, numeric
    /// pad) never end up in a recorded combo. Lives in `Settings/UI` because it touches `NSEvent` —
    /// `Core` stays AppKit-free (ADR 0004), mirroring the `CGEventFlags` map in `ShortcutsLive`.
    init(_ flags: NSEvent.ModifierFlags) {
        var result: ShortcutModifiers = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.control) { result.insert(.control) }
        self = result
    }
}
