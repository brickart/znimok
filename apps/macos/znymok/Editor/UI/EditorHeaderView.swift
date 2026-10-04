import AppKit
import SwiftUI

/// The single-row Editor Header (CONTEXT.md "Editor Header") — the locked native unified-toolbar
/// design from the (now-removed) prototype. ~52pt tall on a `.bar` material; the header *is* the
/// title bar (the window draws no native one). Every eventual control is present so the geometry is
/// fixed now and won't reflow when Layer 4 adds styling and zoom; in Slice 1 only Copy and Save are
/// wired live, the rest are visual stubs.
struct EditorHeaderView: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        HStack(spacing: 12) {
            TrafficLights(onClose: model.onClose,
                          onMiniaturize: model.onMiniaturize,
                          onZoom: model.onZoom)

            separator

            toolbar

            Spacer(minLength: 12)

            // Contextual Modifiers (CONTEXT.md): one fixed slot whose contents swap with the
            // active tool or selected object — empty with Select active and nothing selected. The
            // frame is frozen at the fullest eventual content (Slice 4 adds fill, width, size,
            // redaction controls) so the surrounding header never reflows as contents swap.
            modifierSlot
                .frame(width: 240, height: 28, alignment: .trailing)

            zoomControls

            HStack(spacing: 2) {
                iconButton("arrow.uturn.backward", action: model.undo).disabled(!model.editor.canUndo)
                iconButton("arrow.uturn.forward", action: model.redo).disabled(!model.editor.canRedo)
            }

            separator

            Button(action: model.copyImage) {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .buttonStyle(.borderedProminent)
            .tint(.editorAccent)

            Button(action: model.savePNG) {
                Label("Save", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(.bordered)
        }
        .padding(.leading, 20)
        .padding(.trailing, 14)
        .frame(height: 52)
        .frame(maxWidth: .infinity)
        // Drag the window by the header (it *is* the title bar) — behind the controls, in front of the
        // material so empty-bar space and the non-interactive labels move the window.
        .background(WindowDragArea())
        .background(.bar)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(nsColor: .separatorColor)).frame(height: 1)
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .frame(width: 1, height: 18)
            .allowsHitTesting(false)
    }

    /// All ten tools as one row of compact icon-only buttons grouped by family with thin dividers —
    /// **Select · Crop ‖ Arrow · Line · Rectangle · Ellipse · Freehand ‖ Text · Number ‖ Redaction**
    /// (CONTEXT.md "Editor Header"). Crop is the one reserved slot left — present so the geometry is
    /// fixed now and won't reflow when the final Layer 5 slice wires it — but inert until then.
    private var toolbar: some View {
        HStack(spacing: 2) {
            toolButton(.select, symbol: "cursorarrow", help: "Select")
            toolButton(.crop, symbol: "crop", help: "Crop")

            groupDivider

            toolButton(.arrow, symbol: "arrow.up.right", help: "Arrow")
            toolButton(.line, symbol: "line.diagonal", help: "Line")
            toolButton(.rectangle, symbol: "rectangle", help: "Rectangle")
            toolButton(.ellipse, symbol: "oval", help: "Ellipse")
            toolButton(.freehand, symbol: "scribble", help: "Freehand")

            groupDivider

            toolButton(.text, symbol: "textformat", help: "Text")
            toolButton(.number, symbol: "number", help: "Number")

            groupDivider

            // Manual Redaction: labeled Blur (the familiar name) though the effect is Pixelate —
            // it communicates stronger hiding (CONTEXT.md "Manual Redaction").
            toolButton(.redaction, symbol: "checkerboard.rectangle", help: "Blur")
        }
    }

    /// A family divider between tool groups — the thin separator with a touch of breathing room.
    private var groupDivider: some View { separator.padding(.horizontal, 4) }

    /// The Contextual Modifiers slot contents for the engine's `contextualTool` — the full
    /// CONTEXT.md matrix in the locked chip design (issue #45 prototype): labeled capsule chips
    /// opening preset popovers. Arrow shows color + stroke width; Rectangle stroke + fill + width;
    /// Text color + size; Redaction mode + strength. Presets only — no numeric inputs.
    @ViewBuilder
    private var modifierSlot: some View {
        switch model.editor.contextualTool {
        case .crop:
            // The Crop modifier slot (ADR 0010): a live `W × H px` readout + Reset — no Apply/Cancel
            // (Enter/Esc are the verbs) and no aspect-ratio presets.
            cropModifiers
        case .arrow, .line, .freehand:
            // Line and Freehand share the Arrow's modifiers: stroke color + the shared stroke-width
            // control.
            HStack(spacing: 6) { colorChip("Color"); widthChip }
        case .rectangle, .ellipse:
            // Ellipse carries the Rectangle's exact modifier set: stroke, Fill (None + swatches), width.
            HStack(spacing: 6) { colorChip("Stroke"); fillChip; widthChip }
        case .text:
            HStack(spacing: 6) { colorChip("Color"); sizeChip }
        case .number:
            // The badge's fill color swatch + its S/M/L size (CONTEXT.md "Number Marker"). The digit
            // color is auto-contrast, so there's no second color control.
            HStack(spacing: 6) { numberFillChip; markerSizeChip }
        case .redaction:
            HStack(spacing: 6) { modeChip; strengthChip }
        case .select, nil:
            EmptyView()
        }
    }

    /// The style the chips display — the engine guarantees it exists whenever the slot is visible.
    private var chipStyle: Annotation.Style { model.editor.contextualStyle ?? .default }

    /// The Crop tool's modifier slot: the live frame size and a Reset to the full image.
    private var cropModifiers: some View {
        HStack(spacing: 8) {
            Text(model.cropSizeText ?? "")
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Button("Reset") { model.resetCrop() }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.editorAccent)
                .help("Reset the crop frame to the full image")
        }
    }

    private func colorChip(_ label: String) -> some View {
        ModifierChip(label: label, help: "\(label): pick a color") {
            ColorWell(color: chipStyle.strokeColor.color)
        } popover: { dismiss in
            SwatchGrid(current: chipStyle.strokeColor) { picked in
                model.setStrokeColor(picked)
                dismiss()
            }
            .padding(10)
        }
    }

    private var fillChip: some View {
        ModifierChip(label: "Fill", help: "Fill: pick a color or None") {
            if let fill = chipStyle.fillColor {
                ColorWell(color: fill.color)
            } else {
                NoneWell()
            }
        } popover: { dismiss in
            VStack(alignment: .leading, spacing: 8) {
                NoneRow(isCurrent: chipStyle.fillColor == nil) {
                    model.setFillColor(nil)
                    dismiss()
                }
                SwatchGrid(current: chipStyle.fillColor) { picked in
                    model.setFillColor(picked)
                    dismiss()
                }
            }
            .padding(10)
        }
    }

    private var widthChip: some View {
        ModifierChip(label: "Width", help: "Width: pick a stroke width") {
            WidthWell(width: chipStyle.strokeWidth)
        } popover: { dismiss in
            WidthPopover(current: chipStyle.strokeWidth) { picked in
                model.setStrokeWidth(picked)
                dismiss()
            }
        }
    }

    private var sizeChip: some View {
        ModifierChip(label: "Size", help: "Size: pick a text size") {
            Text(textSizes.first { $0.size == chipStyle.fontSize }?.name.prefix(1) ?? "M")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 15, height: 15)
        } popover: { dismiss in
            OptionPopover(options: textSizes.map { ($0.name, $0.size) },
                          current: chipStyle.fontSize) { picked in
                model.setFontSize(picked)
                dismiss()
            }
        }
    }

    /// The Number Marker badge's fill swatch — preset colors only, no None (a badge always has a fill).
    private var numberFillChip: some View {
        ModifierChip(label: "Fill", help: "Fill: pick the badge color") {
            ColorWell(color: (chipStyle.fillColor ?? chipStyle.strokeColor).color)
        } popover: { dismiss in
            SwatchGrid(current: chipStyle.fillColor) { picked in
                model.setFillColor(picked)
                dismiss()
            }
            .padding(10)
        }
    }

    /// The Number Marker badge's discrete Small/Medium/Large size.
    private var markerSizeChip: some View {
        ModifierChip(label: "Size", help: "Size: pick a badge size") {
            Text(markerSizes.first { $0.size == chipStyle.markerSize }?.name.prefix(1) ?? "M")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 15, height: 15)
        } popover: { dismiss in
            OptionPopover(options: markerSizes.map { ($0.name, $0.size) },
                          current: chipStyle.markerSize) { picked in
                model.setMarkerSize(picked)
                dismiss()
            }
        }
    }

    private var modeChip: some View {
        ModifierChip(label: chipStyle.redactionMode == .pixelate ? "Pixelate" : "Blur",
                     help: "Effect: Pixelate or Blur") {
            Image(systemName: chipStyle.redactionMode == .pixelate
                  ? "squareshape.split.3x3" : "drop")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.primary)
        } popover: { dismiss in
            OptionPopover(options: [("Pixelate", RedactionEffect.Mode.pixelate),
                                    ("Blur", RedactionEffect.Mode.blur)],
                          current: chipStyle.redactionMode) { picked in
                model.setRedactionMode(picked)
                dismiss()
            }
        }
    }

    private var strengthChip: some View {
        let names: [(String, RedactionEffect.Strength)] =
            [("Light", .light), ("Medium", .medium), ("Strong", .strong)]
        return ModifierChip(label: names.first { $0.1 == chipStyle.redactionStrength }?.0 ?? "Strong",
                            help: "Strength: how strongly content is hidden") {
            EmptyView()
        } popover: { dismiss in
            OptionPopover(options: names, current: chipStyle.redactionStrength) { picked in
                model.setRedactionStrength(picked)
                dismiss()
            }
        }
    }

    /// Basic Zoom (CONTEXT.md): live percentage readout with step buttons either side and a menu for
    /// the fit / pixel-perfect-100% resets. Fixed-width label so the header never reflows as the
    /// percentage changes.
    private var zoomControls: some View {
        HStack(spacing: 0) {
            iconButton("minus.magnifyingglass", action: model.zoomOut)
                .disabled(!model.canZoomOut)

            Menu {
                Button("Zoom to Fit") { model.zoomToFit() }
                    .keyboardShortcut("0")
                Button("Actual Size (100%)") { model.zoomToActualSize() }
                    .keyboardShortcut("1")
            } label: {
                HStack(spacing: 3) {
                    Text(model.zoomLabel)
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(.secondary)
                .frame(width: 48)
                .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            iconButton("plus.magnifyingglass", action: model.zoomIn)
                .disabled(!model.canZoomIn)
        }
    }

    private func toolButton(_ tool: EditorState.Tool, symbol: String, help: String) -> some View {
        ToolButton(symbol: symbol,
                   isSelected: model.editor.tool == tool,
                   action: { model.selectTool(tool) })
            .help(help)
    }

    private func iconButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 30, height: 28)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
    }
}

/// A borderless tool button with the Preview/Finder selected-item feel: accent wash + accent-tinted
/// glyph when selected, a faint gray on hover otherwise.
private struct ToolButton: View {
    let symbol: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isSelected ? Color.editorAccent : .primary)
                .frame(width: 32, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(background)
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }

    private var background: Color {
        if isSelected { return Color.editorAccent.opacity(0.14) }
        if isHovering { return Color.primary.opacity(0.07) }
        return .clear
    }
}

/// The Color Swatches presets (CONTEXT.md): compact preset swatches only — no full color picker,
/// no hex input — led by the Default Annotation Style orange-red.
private let presetColors: [(name: String, color: RGBAColor)] = [
    ("Orange-red", .defaultAnnotation),
    ("Yellow", RGBAColor(red: 0.98, green: 0.79, blue: 0.10, alpha: 1)),
    ("Green", RGBAColor(red: 0.22, green: 0.72, blue: 0.32, alpha: 1)),
    ("Blue", RGBAColor(red: 0.16, green: 0.48, blue: 0.95, alpha: 1)),
    ("Purple", RGBAColor(red: 0.58, green: 0.32, blue: 0.89, alpha: 1)),
    ("Pink", RGBAColor(red: 0.95, green: 0.32, blue: 0.62, alpha: 1)),
    ("Black", RGBAColor(red: 0.12, green: 0.12, blue: 0.12, alpha: 1)),
    ("White", RGBAColor(red: 1, green: 1, blue: 1, alpha: 1))
]

/// The discrete stroke-width steps (CONTEXT.md "Default Annotation Style": ultra-thin to wide, no
/// numeric input), in image pixels — one control shared by Arrow and Rectangle.
private let strokeWidths: [(name: String, width: CGFloat)] = [
    ("Ultra-thin", 1),
    ("Thin", 2),
    ("Medium", 4),
    ("Thick", 8),
    ("Wide", 12)
]

/// The Text tool's S/M/L sizes in image pixels — Medium is the Default Annotation Style's 32.
private let textSizes: [(name: String, size: CGFloat)] = [
    ("Small", 22),
    ("Medium", 32),
    ("Large", 44)
]

/// The Number Marker tool's discrete S/M/L badge sizes — Medium is the Number default.
private let markerSizes: [(name: String, size: MarkerSize)] = [
    ("Small", .small),
    ("Medium", .medium),
    ("Large", .large)
]

/// One labeled Contextual Modifier chip (the locked issue #45 design): a small "well" view + label
/// + chevron in a capsule, opening a preset popover. Presets only — no numeric inputs, no free
/// pickers.
private struct ModifierChip<Well: View, PopoverContent: View>: View {
    let label: String
    let help: String
    @ViewBuilder let well: () -> Well
    @ViewBuilder let popover: (_ dismiss: @escaping () -> Void) -> PopoverContent

    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            HStack(spacing: 4) {
                well()
                Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(Capsule().fill(Color.primary.opacity(0.06)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            popover { isPresented = false }
        }
    }
}

/// A chip well showing a picked color.
private struct ColorWell: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
            .frame(width: 15, height: 15)
    }
}

/// A chip well for Rectangle Fill's None option: an empty well with the classic red slash.
private struct NoneWell: View {
    var body: some View {
        Circle()
            .fill(Color(nsColor: .windowBackgroundColor))
            .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
            .overlay(slash)
            .frame(width: 15, height: 15)
    }

    private var slash: some View {
        Capsule()
            .fill(Color(red: 0.9, green: 0.25, blue: 0.2))
            .frame(width: 1.5, height: 12)
            .rotationEffect(.degrees(45))
    }
}

/// A chip well previewing the current stroke width as a horizontal line.
private struct WidthWell: View {
    let width: CGFloat

    var body: some View {
        Capsule()
            .fill(Color.primary.opacity(0.75))
            .frame(width: 14, height: lineHeight)
            .frame(width: 15, height: 15)
    }

    /// Image-pixel widths squeezed into chip-sized line heights (1...7.5pt).
    private var lineHeight: CGFloat { min(max(width * 0.6, 1), 7.5) }
}

/// The Color Swatches grid: two rows of preset wells, the current one ringed.
private struct SwatchGrid: View {
    let current: RGBAColor?
    let onPick: (RGBAColor) -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach([Array(0..<4), Array(4..<8)], id: \.first) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { index in
                        swatch(index)
                    }
                }
            }
        }
    }

    private func swatch(_ index: Int) -> some View {
        Button { onPick(presetColors[index].color) } label: {
            Circle()
                .fill(presetColors[index].color.color)
                .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
                .frame(width: 20, height: 20)
                .overlay(Circle().strokeBorder(Color.accentColor,
                                               lineWidth: current == presetColors[index].color ? 2 : 0)
                    .padding(-3))
        }
        .buttonStyle(.plain)
        .help(presetColors[index].name)
    }
}

/// The Fill popover's None choice, above the swatch grid.
private struct NoneRow: View {
    let isCurrent: Bool
    let onPick: () -> Void

    var body: some View {
        Button(action: onPick) {
            HStack(spacing: 6) {
                NoneWell()
                Text("None").font(.system(size: 12))
                Spacer(minLength: 0)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .semibold))
                    .opacity(isCurrent ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A list popover of named preset choices, the current one checked.
private struct OptionPopover<Value: Equatable>: View {
    let options: [(name: String, value: Value)]
    let current: Value
    let onPick: (Value) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                Button { onPick(options[index].value) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .opacity(current == options[index].value ? 1 : 0)
                        Text(options[index].name).font(.system(size: 12))
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .frame(minWidth: 110, alignment: .leading)
    }
}

/// The stroke-width popover: each discrete step previewed as a line at its own thickness.
private struct WidthPopover: View {
    let current: CGFloat
    let onPick: (CGFloat) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(strokeWidths.indices, id: \.self) { index in
                let option = strokeWidths[index]
                Button { onPick(option.width) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .opacity(current == option.width ? 1 : 0)
                        Capsule()
                            .fill(Color.primary.opacity(0.75))
                            .frame(width: 28, height: min(max(option.width * 0.6, 1), 7.5))
                        Text(option.name).font(.system(size: 12))
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("\(option.name)")
            }
        }
        .padding(8)
        .frame(minWidth: 130, alignment: .leading)
    }
}

/// Custom-drawn traffic lights, vertically centered on the tall bar and wired to the real window
/// actions. The native buttons are hidden by the window controller because AppKit pins them to the
/// top ~28pt strip, where they'd float too high in a 52pt header.
private struct TrafficLights: View {
    let onClose: () -> Void
    let onMiniaturize: () -> Void
    let onZoom: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            light(Color(red: 1.0, green: 0.37, blue: 0.34), action: onClose)
            light(Color(red: 1.0, green: 0.74, blue: 0.18), action: onMiniaturize)
            light(Color(red: 0.24, green: 0.79, blue: 0.25), action: onZoom)
        }
    }

    private func light(_ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle()
                .fill(color)
                .overlay(Circle().strokeBorder(.black.opacity(0.12), lineWidth: 0.5))
                .frame(width: 12, height: 12)
        }
        .buttonStyle(.plain)
    }
}

/// A transparent region that drags the host window when dragged — placed behind the Editor Header so
/// the header acts as the title bar (the window draws no native one), while the canvas below stays
/// free to draw. This replaces window-wide `isMovableByWindowBackground`, which also swallowed canvas
/// drags and made drawing impossible. `performDrag` begins AppKit's modal window-move loop directly,
/// so interactive controls layered on top keep their own clicks.
private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}
