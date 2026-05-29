#if DEBUG
import SwiftUI

/// Debug-only inspector strip at the bottom of the editor window.
///
/// Exposes window/canvas state and session metadata during development.
/// Excluded from Release builds via conditional compilation — never shipped (issue #6 AC).
struct EditorDevTools: View {
    let session: EditorSession
    let zoomLevel: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Editor DevTools", systemImage: "wrench.and.screwdriver")
                .font(.caption.bold())
            Divider()
            HStack(alignment: .top, spacing: 20) {
                devColumn("Session") {
                    devRow("ID",    String(session.id.uuidString.prefix(8)) + "…")
                    devRow("Image", session.image != nil ? "present" : "none")
                }
                devColumn("Canvas") {
                    devRow("Zoom", String(format: "%.0f%%", zoomLevel * 100))
                    if let sz = session.image?.size {
                        devRow("Size", "\(Int(sz.width)) x \(Int(sz.height)) pt")
                    }
                }
            }
        }
        .padding(8)
        .background(Color.yellow.opacity(0.12))
        .overlay(Rectangle().stroke(Color.yellow.opacity(0.4), lineWidth: 1))
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func devColumn(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2.bold().uppercaseSmallCaps())
            content()
        }
    }

    @ViewBuilder
    private func devRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label + ":").foregroundStyle(.secondary)
            Text(value).fontDesign(.monospaced)
        }
        .font(.caption)
    }
}
#endif
