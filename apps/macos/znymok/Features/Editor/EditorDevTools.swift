#if DEBUG
import SwiftUI

/// Debug-only inspector strip at the bottom of the editor window.
///
/// Exposes window/canvas state, annotation data, and export metadata during development.
/// Excluded from Release builds via conditional compilation — never shipped (PRD #90–#91).
struct EditorDevTools: View {
    let session: EditorSession
    let zoomLevel: CGFloat
    @ObservedObject var canvas: AnnotationCanvas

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
                    devRow("Zoom",     String(format: "%.0f%%", zoomLevel * 100))
                    devRow("Tool",     canvas.activeTool.rawValue)
                    devRow("Selected", canvas.selectedID.map { String($0.uuidString.prefix(8)) + "…" } ?? "none")
                    devRow("Total",    "\(canvas.annotations.count)")
                    if let sz = session.image?.size {
                        devRow("Size", "\(Int(sz.width)) × \(Int(sz.height)) pt")
                    }
                }
                devColumn("History") {
                    devRow("Undo",  "\(canvas.historyUndoDepth)")
                    devRow("Redo",  "\(canvas.historyRedoDepth)")
                    devRow("CanUndo", canvas.canUndo ? "yes" : "no")
                    devRow("CanRedo", canvas.canRedo ? "yes" : "no")
                }
                if !redactions.isEmpty {
                    devColumn("Redactions") {
                        ForEach(redactions.indices, id: \.self) { i in
                            let ann = redactions[i]
                            if case .blur(let bounds) = ann.geometry {
                                devRow(
                                    "#\(i + 1)",
                                    "\(ann.style.redactionMode.rawValue)/\(ann.style.redactionStrength.rawValue) \(Int(bounds.width))×\(Int(bounds.height))"
                                )
                            }
                        }
                    }
                }
                devColumn("Export Meta") {
                    devRow("Redactions", "\(redactions.count)")
                    devRow("Flatten",    redactions.isEmpty ? "none" : "pending")
                    if let sz = session.image?.size {
                        devRow("Out Bounds", "\(Int(sz.width))×\(Int(sz.height))")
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

    private var redactions: [Annotation] {
        canvas.annotations.filter {
            guard case .blur = $0.geometry else { return false }
            return true
        }
    }

    private func devColumn(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2.bold().uppercaseSmallCaps())
            content()
        }
    }

    private func devRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label + ":").foregroundStyle(.secondary)
            Text(value).fontDesign(.monospaced)
        }
        .font(.caption)
    }
}
#endif
