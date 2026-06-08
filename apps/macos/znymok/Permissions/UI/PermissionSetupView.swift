import AppKit
import SwiftUI

/// Drives the Permission Setup window from the pure `PermissionSetupState` (ADR 0004). Holds the
/// current view state, opens Settings panes through the `PermissionsService`, and exposes a
/// `refresh()` that re-reads grants, runs the capture-probe, and re-applies the pure mapping. A
/// light poll (`permissionSetupPollInterval`) plus an `NSApplication.didBecomeActiveNotification`
/// observer keep the rows in sync with System Settings even while the Settings window stays focused
/// — granting a permission flips its row without returning to or reopening Znymok. When the probe
/// reports the "granted but needs relaunch" state it raises `onRelaunchNeeded` for the controller's
/// Relaunch popup.
@MainActor
final class PermissionSetupViewModel: ObservableObject {
    /// On every change, a fresh transition into `shouldRelaunch` fires `onRelaunchNeeded` exactly
    /// once so the controller raises Znymok's own Relaunch popup without re-prompting each poll.
    @Published private(set) var state: PermissionSetupState {
        didSet {
            if state.shouldRelaunch && !oldValue.shouldRelaunch {
                onRelaunchNeeded()
            }
        }
    }

    private let service: PermissionsService

    /// Re-reads grants while the window is open so the rows track Settings without needing focus.
    private var pollTimer: Timer?

    /// Re-checks the moment Znymok becomes active (e.g. the user switches back from System
    /// Settings), so a just-granted permission flips its row without waiting for the next poll tick.
    private var activeObserver: NSObjectProtocol?

    /// Closes the window. Called by the Done button and by the auto-close timer once complete.
    var onClose: () -> Void = {}

    /// Raised when grants reach the "granted but needs relaunch" state, so the controller can show
    /// Znymok's own Relaunch popup (PRD User Stories 10–11).
    var onRelaunchNeeded: () -> Void = {}

    init(service: PermissionsService) {
        self.service = service
        self.state = PermissionSetupState(grants: service.currentGrants())
    }

    deinit {
        pollTimer?.invalidate()
    }

    /// Open the System Settings pane for a row's permission.
    func setUp(_ permission: RequiredPermission) {
        service.openSettings(for: permission)
    }

    /// Re-read grants, run the capture-probe when Screen Recording reads granted, and re-apply the
    /// pure state mapping. The probe is what separates a working grant from one that needs a
    /// relaunch, so the rows, the ready state, and the Relaunch decision all stay in sync.
    func refresh() {
        Task { @MainActor in
            let grants = service.currentGrants()
            let probe = grants.screenRecording ? await service.probeCapture() : .notRun
            state = PermissionSetupState(grants: grants, captureProbe: probe)
        }
    }

    /// Begin tracking grants while the window is on screen: refresh immediately, on a light poll,
    /// and whenever Znymok becomes active — so a permission granted in Settings is reflected without
    /// the window needing focus or a manual reopen.
    func startPolling() {
        refresh()
        if activeObserver == nil {
            activeObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
        }
        guard pollTimer == nil else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: permissionSetupPollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    /// Stop tracking grants — when the window closes.
    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
        if let activeObserver {
            NotificationCenter.default.removeObserver(activeObserver)
            self.activeObserver = nil
        }
    }

    /// Quit and relaunch Znymok to apply a Screen Recording grant that needs it.
    func relaunch() {
        service.relaunch()
    }

    func done() {
        onClose()
    }
}

/// Znymok's focused first-run permission surface (PRD User Stories 5–8, 12) — not a marketing
/// tour. One row per required permission with its live granted/needs-action state and a button
/// that deep-links to the right System Settings pane; when everything is granted it shows the
/// completed "Znymok is ready" state and auto-closes after `permissionSetupAutoCloseDelay`.
struct PermissionSetupView: View {
    @ObservedObject var viewModel: PermissionSetupViewModel

    var body: some View {
        VStack(spacing: 0) {
            AppPreviewView()
                .padding(.top, 24)
                .padding(.horizontal, 28)
            header
            content
        }
        .frame(width: 480)
        .onAppear { viewModel.startPolling() }
        .onDisappear { viewModel.stopPolling() }
        .onChange(of: viewModel.state.isComplete) { _, isComplete in
            guard isComplete else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + permissionSetupAutoCloseDelay) {
                viewModel.done()
            }
        }
    }

    @ViewBuilder
    private var header: some View {
        VStack(spacing: 8) {
            switch viewModel.state.title {
            case .needsPermissions:
                Text("Welcome to Znymok")
                    .font(.system(size: 26, weight: .bold))
                Text("Grant two permissions to get started.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            case .ready:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.green)
                Text("Znymok is ready")
                    .font(.system(size: 26, weight: .bold))
                Text("All set — you can capture anytime.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 32)
        .padding(.bottom, 24)
        .padding(.horizontal, 28)
    }

    @ViewBuilder
    private var content: some View {
        VStack(spacing: 12) {
            PermissionRow(
                permission: .screenRecording,
                icon: "video.fill",
                title: "Screen Recording",
                explanation: "Needed to capture your screen with ⌘⇧1.",
                state: viewModel.state.rowState(for: .screenRecording),
                action: { viewModel.setUp(.screenRecording) }
            )
            PermissionRow(
                permission: .accessibility,
                icon: "accessibility",
                title: "Accessibility",
                explanation: "Needed to register the global keyboard shortcut.",
                state: viewModel.state.rowState(for: .accessibility),
                action: { viewModel.setUp(.accessibility) }
            )

            if viewModel.state.isComplete {
                Button("Done") { viewModel.done() }
                    .keyboardShortcut(.defaultAction)
                    .padding(.top, 8)
            }
        }
        .padding(20)
    }
}

/// One Permission Setup row: an icon tile, the permission name and why Znymok needs it, and a
/// trailing status circle (empty = needs action, green check = granted). The whole row is the
/// click target — tapping it opens the right System Settings pane — so it highlights on hover and
/// shows the pointing-hand cursor to advertise that it's interactive.
private struct PermissionRow: View {
    let permission: RequiredPermission
    let icon: String
    let title: String
    let explanation: String
    let state: PermissionRowState
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                iconTile
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(explanation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    // Always laid out so granting a permission (which hides the link) doesn't
                    // re-center the title/description — only its visibility changes.
                    Text("Set up \(title)")
                        .font(.subheadline)
                        .foregroundStyle(Color.accentColor)
                        .padding(.top, 2)
                        .opacity(state == .needsAction ? 1 : 0)
                        .accessibilityHidden(state != .needsAction)
                }
                Spacer(minLength: 12)
                trailing
            }
            .padding(12)
            .contentShape(Rectangle())
            .background(rowBackground)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }

    private var iconTile: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.accentColor.opacity(0.15))
            .frame(width: 44, height: 44)
            .overlay(
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            )
    }

    @ViewBuilder
    private var trailing: some View {
        switch state {
        case .needsAction:
            Circle()
                .strokeBorder(Color.secondary.opacity(0.4), lineWidth: 1.5)
                .frame(width: 22, height: 22)
                .accessibilityLabel("Needs setup")
        case .granted:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(.green)
                .accessibilityLabel("Granted")
        }
    }

    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(isHovering ? Color(nsColor: .quaternaryLabelColor) : Color.clear)
    }
}

/// Placeholder for the eventual product screenshot or animated GIF. A gradient-gray card with a
/// camera glyph and caption, matching the reference's "App Preview" box. Swap the contents for an
/// `Image("AppPreview")` (asset catalog) or an animated preview when the asset is ready.
private struct AppPreviewView: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(nsColor: .quaternaryLabelColor), Color(nsColor: .tertiaryLabelColor)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(height: 200)
            .frame(maxWidth: .infinity)
            .overlay(
                VStack(spacing: 8) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 36, weight: .regular))
                    Text("App Preview")
                        .font(.callout)
                }
                .foregroundStyle(.secondary)
            )
    }
}
