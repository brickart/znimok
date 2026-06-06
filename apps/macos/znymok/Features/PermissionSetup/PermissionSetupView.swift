import AppKit
import SwiftUI

/// The focused Permission Setup window: explains and tracks the macOS permissions Znymok needs before
/// Region Capture can run. Shows the screenshot preview slot and one onboarding-style row per required
/// permission. Debug builds add Internal Devtools (bottom-right) for forcing row states and completion.
struct PermissionSetupView: View {
    @ObservedObject var model: PermissionSetupModel

    var body: some View {
        ZStack(alignment: .top) {
            accentGradient
            VStack(spacing: 0) {
                screenshotPlaceholder
                VStack(spacing: 28) {
                    header
                    if model.isCompleted {
                        readyStateView
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.7).combined(with: .opacity),
                                removal: .opacity
                            ))
                    } else {
                        permissionTimeline
                            .transition(.opacity)
                    }
                }
                .padding(32)
                .animation(.spring(response: 0.35, dampingFraction: 0.75), value: model.isCompleted)
            }
        }
        .frame(width: 480)
        .overlay(alignment: .bottomTrailing) {
            #if DEBUG
            PermissionSetupDevtools(model: model)
                .padding(16)
            #endif
        }
        .onAppear { model.refresh() }
    }

    private var accentGradient: some View {
        LinearGradient(
            colors: [Color.accentColor.opacity(0.15), .clear],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 120)
        .frame(maxWidth: .infinity)
    }

    private var screenshotPlaceholder: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color(nsColor: .separatorColor).opacity(0.12))
            .frame(height: 160)
            .overlay {
                VStack(spacing: 8) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 32, weight: .regular))
                        .foregroundStyle(.secondary)
                    Text("Preview")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 32)
            .accessibilityHidden(true)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text(model.isCompleted ? "Znymok is ready" : "Znymok needs permission")
                .font(.largeTitle)
                .fontWeight(.bold)
                .fontDesign(.rounded)
                .multilineTextAlignment(.center)
            Text(model.isCompleted
                 ? "All set. This window closes automatically."
                 : "Grant the permissions below so Znymok can capture your screen.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var permissionTimeline: some View {
        VStack(spacing: 12) {
            ForEach(model.rows) { row in
                PermissionRowView(row: row) {
                    model.openSettings(for: row.kind)
                }
            }
        }
    }

    private var readyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(.green)
            Button("Done") { model.done() }
                .keyboardShortcut(.defaultAction)
        }
        .padding(.vertical, 32)
    }

}

/// A single permission row matching the onboarding setup style.
private struct PermissionRowView: View {
    let row: PermissionRow
    let action: () -> Void
    @State private var isHovering = false
    @State private var iconScale: CGFloat = 1.0

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            iconTile
            textColumn
            Spacer()
            statusIcon
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.primary.opacity((isHovering && row.status != .granted) ? 0.06 : 0))
                .animation(.easeInOut(duration: 0.15), value: isHovering)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
            if hovering && row.status != .granted {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
        .onTapGesture {
            guard row.status != .granted else { return }
            action()
        }
        .help(row.status == .granted ? "Granted" : row.setupActionTitle)
    }

    private var iconTile: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.accentColor.opacity(0.12))
                .frame(width: 50, height: 50)
            Group {
                if row.status == .checking {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: row.systemImageName)
                }
            }
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(Color.accentColor)
        }
        .scaleEffect(iconScale)
        .onChange(of: row.status) { status in
            guard status == .granted else { return }
            iconScale = 0.8
            withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { iconScale = 1.0 }
        }
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(row.title)
                .font(.title3)
                .fontWeight(.semibold)
            Text(row.explanation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(row.setupActionTitle, action: action)
                .buttonStyle(.link)
                .font(.subheadline)
                .opacity(row.status == .granted ? 0 : 1)
                .disabled(row.status == .granted)
                .animation(.easeInOut(duration: 0.2), value: row.status)
        }
    }

    private var statusIcon: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.25), lineWidth: 1.5)
                .frame(width: 28, height: 28)
                .opacity(row.status == .granted ? 0 : 1)
            Circle()
                .fill(Color.accentColor)
                .frame(width: 28, height: 28)
                .scaleEffect(row.status == .granted ? 1 : 0.3)
                .opacity(row.status == .granted ? 1 : 0)
            if row.status == .checking {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 28, height: 28)
            }
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .scaleEffect(row.status == .granted ? 1 : 0.3)
                .opacity(row.status == .granted ? 1 : 0)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: row.status)
    }
}

#if DEBUG
/// Debug-only Internal Devtools for Permission Setup: force each row's status and the completion
/// behavior so the window's states can be exercised during development and acceptance. The surrounding
/// `#if DEBUG` keeps this out of release builds.
private struct PermissionSetupDevtools: View {
    @ObservedObject var model: PermissionSetupModel
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Image(systemName: "ladybug.fill")
        }
        .buttonStyle(.borderless)
        .help("Internal Devtools")
        .popover(isPresented: $isPresented) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Permission Devtools").font(.headline)
                ForEach(model.rows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title).font(.subheadline.bold())
                        Picker("", selection: statusBinding(for: row.kind)) {
                            Text("Checking").tag(PermissionStatus.checking)
                            Text("Missing").tag(PermissionStatus.missing)
                            Text("Granted").tag(PermissionStatus.granted)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }
                Divider()
                Button("Force completed") { model.debugForceCompleted() }
                Button("Reset to live") { model.debugReset() }
            }
            .padding()
            .frame(width: 280)
        }
    }

    private func statusBinding(for kind: PermissionKind) -> Binding<PermissionStatus> {
        Binding(
            get: { model.rows.first(where: { $0.kind == kind })?.status ?? .missing },
            set: { model.debugSet($0, for: kind) }
        )
    }
}
#endif
