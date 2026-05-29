import SwiftUI

/// The focused Permission Setup window: explains and tracks the macOS permissions Znymok needs before
/// Region Capture can run. Shows one row per required permission, a placeholder area reserved for a
/// future product/marketing image, and a Permission Completion state with a Done action. Debug builds
/// add Internal Devtools (bottom-right) for forcing row states and completion.
struct PermissionSetupView: View {
    @ObservedObject var model: PermissionSetupModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            placeholderImage
            header
            VStack(spacing: 12) {
                ForEach(model.rows) { row in
                    PermissionRowView(row: row, completed: model.isCompleted)
                }
            }
            footer
        }
        .padding(24)
        .frame(width: 420)
        .overlay(alignment: .bottomTrailing) {
            #if DEBUG
            PermissionSetupDevtools(model: model)
                .padding(8)
            #endif
        }
        .onAppear { model.refresh() }
    }

    /// Reserved layout slot for a future product or marketing image; intentionally a quiet placeholder.
    private var placeholderImage: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.secondary.opacity(0.12))
            .frame(height: 140)
            .overlay(
                Image(systemName: "photo")
                    .font(.system(size: 28))
                    .foregroundStyle(.secondary)
            )
            .accessibilityHidden(true)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(model.isCompleted ? "Znymok is ready" : "Znymok needs permission")
                .font(.title2.bold())
            Text(model.isCompleted
                 ? "All set — this window closes automatically."
                 : "Grant the permissions below so Znymok can capture your screen.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var footer: some View {
        if model.isCompleted {
            HStack {
                Spacer()
                Button("Done") { model.done() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

/// A single permission row: status icon, title, and explanation. In the completed phase a granted row
/// shows a filled "completed" check rather than the plain in-progress check.
private struct PermissionRowView: View {
    let row: PermissionRow
    let completed: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            statusIcon
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).font(.headline)
                Text(row.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var statusIcon: some View {
        switch row.status {
        case .checking:
            ProgressView().controlSize(.small)
        case .missing:
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.orange)
        case .granted:
            Image(systemName: completed ? "checkmark.seal.fill" : "checkmark.circle.fill")
                .foregroundStyle(.green)
        }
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
