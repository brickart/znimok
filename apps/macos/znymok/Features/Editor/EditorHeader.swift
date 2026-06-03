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

            // MVP tool placeholders — Text is active; others disabled until their slices land.
            toolButton("arrow.up.left.and.arrow.down.right", tip: "Select / Move (V)", tool: nil)
            toolButton("arrow.right",                        tip: "Arrow (A)",         tool: nil)
            toolButton("rectangle",                          tip: "Rectangle (R)",     tool: nil)
            toolButton("textformat",                         tip: "Text (T)",           tool: .text)
            toolButton("drop.fill",                          tip: "Blur (B)",           tool: nil)

            // Compact text-style modifiers shown only while Text is the active tool.
            if canvas.activeTool == .text {
                divider()
                textStyleControls()
            }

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
        .onKeyPress(characters: CharacterSet(charactersIn: "tT"), phases: .down) { press in
            guard !press.modifiers.contains(.command),
                  !press.modifiers.contains(.shift) else { return .ignored }
            canvas.setActiveTool(.text)
            return .handled
        }
    }

    // MARK: - Private helpers

    private func divider() -> some View {
        Divider().frame(height: 18)
    }

    private func toolButton(_ icon: String, tip: String, tool: AnnotationTool?) -> some View {
        let isActive = tool != nil && canvas.activeTool == tool
        return Button {
            if let tool { canvas.setActiveTool(tool) }
        } label: {
            Image(systemName: icon)
                .foregroundStyle(isActive ? Color.accentColor : Color.primary)
        }
        .help(tip)
        .disabled(tool == nil)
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
}

// MARK: - Style display helpers

extension AnnotationColor {
    var swatchColor: Color {
        switch self {
        case .orangeRed: return Color(red: 1.0, green: 0.27, blue: 0.0)
        case .red:       return .red
        case .yellow:    return .yellow
        case .green:     return .green
        case .blue:      return .blue
        case .white:     return .white
        case .black:     return .black
        }
    }
}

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
