import SwiftUI

/// The compact single-row Editor Header (PRD user story #33–#34).
///
/// Layout left-to-right: traffic-light clearance pad · app name · tools ·
/// contextual modifiers (text style when Text is active; blur mode/strength when Blur is active) ·
/// flexible spacer · Undo/Redo · zoom controls · Copy Image · Save PNG.
/// No sidebars, no multi-row toolbar, no persistent inspector panel (PRD #35).
struct EditorHeader: View {
    @ObservedObject var canvas: AnnotationCanvas
    @Binding var zoomLevel: CGFloat
    var onCopyImage: () -> Void = {}
    var onSavePNG: () -> Void = {}

    var body: some View {
        HStack(spacing: 6) {
            // Clear the traffic-light buttons (full-size content view style).
            Spacer().frame(width: 72)

            Text("Znymok")
                .font(.system(size: 13, weight: .medium))

            divider()

            toolButton("arrow.up.left.and.arrow.down.right", tip: "Select / Move (V)", tool: .selectMove)
            toolButton("arrow.right",                        tip: "Arrow (A)",         tool: .arrow)
            toolButton("rectangle",                          tip: "Rectangle (R)",     tool: .rectangle)
            toolButton("textformat",                         tip: "Text (T)",          tool: .text)
            toolButton("drop.fill",                          tip: "Blur (B)",          tool: .blur)

            // Compact text-style modifiers shown only while Text is the active tool.
            if canvas.activeTool == .text {
                divider()
                textStyleControls()
            }

            // Contextual blur controls shown only while Blur is the active tool.
            if canvas.activeTool == .blur {
                divider()
                blurContextualControls
            }

            Spacer()

            Button(action: { canvas.undo() }) { Image(systemName: "arrow.uturn.backward") }
                .help("Undo (Cmd+Z)").disabled(!canvas.canUndo)
            Button(action: { canvas.redo() }) { Image(systemName: "arrow.uturn.forward") }
                .help("Redo (Cmd+Shift+Z)").disabled(!canvas.canRedo)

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

            Button("Copy Image", action: onCopyImage)
                .buttonStyle(.bordered).controlSize(.small)
                .help("Copy prepared screenshot (Cmd+C)")

            Button("Save PNG…", action: onSavePNG)
                .buttonStyle(.borderedProminent).controlSize(.small)
                .help("Save as PNG (Cmd+S)")

            Spacer().frame(width: 8)
        }
        .frame(height: 44)
        .background(.regularMaterial)
        .buttonStyle(.borderless)
    }

    // MARK: - Private helpers

    private func divider() -> some View {
        Divider().frame(height: 18)
    }

    private func toolButton(_ icon: String, tip: String, tool: AnnotationTool) -> some View {
        Button(action: { canvas.setActiveTool(tool) }) {
            Image(systemName: icon)
                .foregroundStyle(canvas.activeTool == tool ? Color.accentColor : Color.primary)
        }
        .help(tip)
        .background(
            canvas.activeTool == tool
                ? Color.accentColor.opacity(0.15)
                : Color.clear,
            in: RoundedRectangle(cornerRadius: 4)
        )
    }

    /// Compact preset swatches for color + simple size picker for the Text tool (PRD #63–#65).
    @ViewBuilder
    private func textStyleControls() -> some View {
        let style = canvas.currentStyle

        // Color swatches — preset only, no RGB/hex picker (PRD #65).
        ForEach(AnnotationColor.allCases, id: \.rawValue) { color in
            Button {
                var s = canvas.currentStyle
                s.color = color
                canvas.applyStyle(s)
            } label: {
                Circle()
                    .fill(color.swatchColor)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(style.color == color ? Color.primary : .clear, lineWidth: 1.5))
            }
            .help(color.rawValue.capitalized)
        }

        divider()

        // Simple text size — small / medium / large (PRD #63).
        ForEach(TextSize.allCases, id: \.rawValue) { size in
            Button {
                var s = canvas.currentStyle
                s.textSize = size
                canvas.applyStyle(s)
            } label: {
                Text(size.label)
                    .font(.system(size: size.headerFontSize, weight: style.textSize == size ? .bold : .regular))
            }
            .help("Text size: \(size.rawValue)")
        }
    }

    @ViewBuilder
    private var blurContextualControls: some View {
        Picker("Mode", selection: modeBinding) {
            Text("Pixelate").tag(RedactionMode.pixelate)
            Text("Blur").tag(RedactionMode.blur)
        }
        .pickerStyle(.segmented)
        .frame(width: 120)
        .help("Redaction mode")

        Picker("Strength", selection: strengthBinding) {
            Text("L").tag(RedactionStrength.light)
            Text("M").tag(RedactionStrength.medium)
            Text("S").tag(RedactionStrength.strong)
        }
        .pickerStyle(.segmented)
        .frame(width: 80)
        .help("Redaction strength: Light / Medium / Strong")
    }

    private var modeBinding: Binding<RedactionMode> {
        Binding(
            get: { canvas.currentStyle.redactionMode },
            set: { mode in
                var style = canvas.currentStyle
                style.redactionMode = mode
                canvas.applyStyle(style)
            }
        )
    }

    private var strengthBinding: Binding<RedactionStrength> {
        Binding(
            get: { canvas.currentStyle.redactionStrength },
            set: { strength in
                var style = canvas.currentStyle
                style.redactionStrength = strength
                canvas.applyStyle(style)
            }
        )
    }
}

// MARK: - Style display helpers

extension TextSize {
    /// Short label shown in the header swatch.
    var label: String {
        switch self {
        case .small:  return "S"
        case .medium: return "M"
        case .large:  return "L"
        }
    }

    /// Font size used to render the label itself in the header.
    var headerFontSize: CGFloat {
        switch self {
        case .small:  return 10
        case .medium: return 13
        case .large:  return 16
        }
    }
}
