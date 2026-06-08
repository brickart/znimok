import SwiftUI

/// Drives the Permission Setup window from the pure `PermissionSetupState` (ADR 0004). Holds the
/// current view state, opens Settings panes through the `PermissionsService`, and exposes a
/// `refresh()` that re-reads grants and re-applies the pure mapping. In this slice `refresh()` is
/// called when the user returns focus to the window (so the rows and the "Znymok is ready" state
/// can be seen after granting in Settings); the full liveness — a light poll, the app-active
/// observer, the capture-probe, and the Relaunch popup — is the next slice (#17).
@MainActor
final class PermissionSetupViewModel: ObservableObject {
    @Published private(set) var state: PermissionSetupState

    private let service: PermissionsService

    /// Closes the window. Called by the Done button and by the auto-close timer once complete.
    var onClose: () -> Void = {}

    init(service: PermissionsService) {
        self.service = service
        self.state = PermissionSetupState(grants: service.currentGrants())
    }

    /// Open the System Settings pane for a row's permission.
    func setUp(_ permission: RequiredPermission) {
        service.openSettings(for: permission)
    }

    /// Re-read grants and re-apply the pure state mapping.
    func refresh() {
        state = PermissionSetupState(grants: service.currentGrants())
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
            header
            Divider()
            content
        }
        .frame(width: 460)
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
/// trailing control that is either a "Request" button (needs action) or a granted checkmark.
private struct PermissionRow: View {
    let permission: RequiredPermission
    let icon: String
    let title: String
    let explanation: String
    let state: PermissionRowState
    let action: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            iconTile
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            trailing
        }
        .padding(12)
        .background(rowBackground)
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
            Button("Request", action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
        case .granted:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(.green)
                .accessibilityLabel("Granted")
        }
    }

    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(nsColor: .controlBackgroundColor))
    }
}
