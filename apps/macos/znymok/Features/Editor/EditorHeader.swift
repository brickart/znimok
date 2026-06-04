import SwiftUI

/// The compact single-row Editor Header (PRD user story #33–#34).
///
/// Layout left-to-right: traffic-light clearance pad · app name · tool buttons ·
/// flexible spacer · Undo/Redo · zoom controls · Copy Image · Save PNG.
/// No sidebars, no multi-row toolbar, no persistent inspector panel (PRD #35).
struct EditorHeader: View {
    @Binding var zoomLevel: CGFloat
    @ObservedObject var canvas: AnnotationCanvas

    var body: some View {
        HStack(spacing: 6) {
            // Clear the traffic-light buttons (full-size content view style).
            Spacer().frame(width: 72)

            Text("Znymok")
                .font(.system(size: 13, weight: .medium))

            divider()

            // Select/Move — not yet wired
            toolButton("arrow.up.left.and.arrow.down.right", tip: "Select / Move (V)")

            // Arrow tool — active
            Button(action: { canvas.setActiveTool(.arrow) }) {
                Image(systemName: "arrow.right")
                    .foregroundColor(canvas.activeTool == .arrow ? .accentColor : .primary)
            }
            .help("Arrow (A)")
            .keyboardShortcut("a", modifiers: [])

            // Rectangle tool — active
            Button(action: { canvas.setActiveTool(.rectangle) }) {
                Image(systemName: "rectangle")
                    .foregroundColor(canvas.activeTool == .rectangle ? .accentColor : .primary)
            }
            .help("Rectangle (R)")
            .keyboardShortcut("r", modifiers: [])

            // Text, Blur — not yet wired (future issues)
            toolButton("textformat", tip: "Text (T)")
            toolButton("drop.fill",  tip: "Blur (B)")

            Spacer()

            Button(action: {}) { Image(systemName: "arrow.uturn.backward") }
                .help("Undo (Cmd+Z)").disabled(true)
            Button(action: {}) { Image(systemName: "arrow.uturn.forward") }
                .help("Redo (Cmd+Shift+Z)").disabled(true)

            divider()

            Button(action: { zoomLevel = max(0.10, zoomLevel - 0.25) }) {
                Image(systemName: "minus.magnifyingglass")
            }
            .help("Zoom Out")

            Text("\(Int((zoomLevel * 100).rounded()))%")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .frame(minWidth: 38)

            Button(action: { zoomLevel = min(8.0, zoomLevel + 0.25) }) {
                Image(systemName: "plus.magnifyingglass")
            }
            .help("Zoom In")

            divider()

            Button("Copy Image", action: {})
                .buttonStyle(.bordered).controlSize(.small)
                .help("Copy prepared screenshot (Cmd+C)")

            Button("Save PNG…", action: {})
                .buttonStyle(.borderedProminent).controlSize(.small)
                .help("Save as PNG (Cmd+S)")

            Spacer().frame(width: 8)
        }
        .frame(height: 44)
        .background(.regularMaterial)
        .buttonStyle(.borderless)
    }

    private func divider() -> some View {
        Divider().frame(height: 18)
    }

    private func toolButton(_ icon: String, tip: String) -> some View {
        Button(action: {}) { Image(systemName: icon) }
            .help(tip).disabled(true)
    }
}
