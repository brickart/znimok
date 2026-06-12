#if DEBUG
import AppKit
import SwiftUI

// =====================================================================================
// PROTOTYPE — THROWAWAY. DO NOT WIRE, DO NOT SHIP, DELETE AFTER THE HITL REVIEW.
//
// Round 3 (issue #45 HITL gate): the chosen design, for final sign-off —
//   · Labeled chips (round-2 variant D): a "Stroke" chip and, for Rectangle, a "Fill"
//     chip, each a well + label + chevron opening a swatch popover.
//   · NEW: a "Custom" color well in every popover (the native macOS color panel via
//     ColorPicker) alongside the presets. NOTE: this loosens CONTEXT.md "Color
//     Swatches" (_Avoid: full color picker_) — the glossary entry is updated when
//     this design locks.
//
// Run it:   ZNYMOK_PROTOTYPE=modifier-slot <path-to>/Znymok.app/Contents/MacOS/Znymok
//
// Opens on the Rectangle tool (the fullest slot). Switching tools (Select with
// nothing selected → empty slot) must not move the zoom/undo/export controls; dimmed
// stubs stand in for the remaining Slice 4 modifiers.
// =====================================================================================

/// Entry point called from `AppDelegate` at launch. Returns `true` when the prototype
/// took over the launch (the real app — status item, coordinator — is then skipped).
@MainActor
enum PrototypeModifierSlot {
    private static var window: NSWindow?

    static func launchIfRequested() -> Bool {
        guard ProcessInfo.processInfo.environment["ZNYMOK_PROTOTYPE"] == "modifier-slot" else {
            return false
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1020, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        window.title = "PROTOTYPE — Contextual Modifier Slot (throwaway)"
        window.contentView = NSHostingView(rootView: PrototypeRootView())
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
        return true
    }
}

// MARK: - Prototype state (in-memory only)

private enum ProtoTool: String, CaseIterable {
    case select, arrow, rectangle, text, redaction
}

/// The preset palette. Final palette is a wiring decision; these eight exist to judge
/// the control's look, starting from the Default Annotation Style orange-red.
private let presetColors: [(name: String, color: Color)] = [
    ("Orange-red (default)", .editorAccent),
    ("Yellow", Color(red: 0.98, green: 0.79, blue: 0.10)),
    ("Green", Color(red: 0.22, green: 0.72, blue: 0.32)),
    ("Blue", Color(red: 0.16, green: 0.48, blue: 0.95)),
    ("Purple", Color(red: 0.58, green: 0.32, blue: 0.89)),
    ("Pink", Color(red: 0.95, green: 0.32, blue: 0.62)),
    ("Black", Color(red: 0.12, green: 0.12, blue: 0.12)),
    ("White", .white)
]

@MainActor
private final class PrototypeState: ObservableObject {
    /// Opens on Rectangle — the fullest slot (Stroke + Fill chips).
    @Published var tool: ProtoTool = .rectangle
    /// Simulates "Select tool active with a rectangle selected" — the slot then shows the
    /// selected object's modifiers instead of being empty.
    @Published var simulateSelectedRectangle = false
    /// Per-tool stroke color (last-used-wins preview) — any Color, preset or custom.
    @Published var stroke: [ProtoTool: Color] = [
        .arrow: presetColors[0].color, .rectangle: presetColors[0].color, .text: presetColors[0].color
    ]
    /// Rectangle Fill; nil is the None option.
    @Published var fill: Color? = nil

    /// The tool whose modifiers the slot currently shows, or nil for an empty slot.
    var slotTool: ProtoTool? {
        if tool == .select { return simulateSelectedRectangle ? .rectangle : nil }
        return tool
    }

    func strokeColor(for tool: ProtoTool) -> Color {
        stroke[tool] ?? presetColors[0].color
    }

    /// The readout name for a color: its preset name, or "Custom" for a panel-picked one.
    static func name(of color: Color?) -> String {
        guard let color else { return "None" }
        return presetColors.first { $0.color == color }?.name ?? "Custom"
    }
}

// MARK: - Root

private struct PrototypeRootView: View {
    @StateObject private var state = PrototypeState()

    var body: some View {
        VStack(spacing: 0) {
            ReplicaHeader(state: state)
            stateReadout
            Spacer()
            controlBar
        }
        .frame(minWidth: 940, minHeight: 500)
    }

    /// Surface the full relevant state after every action, so the reviewer sees exactly
    /// what a pick changed (which tool's session color, what the slot is bound to).
    private var stateReadout: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("State").font(.headline)
            Text("Active tool: \(state.tool.rawValue)")
            Text("Slot shows: \(state.slotTool?.rawValue ?? "— empty (Select, nothing selected)")")
            colorLine("rectangle stroke", color: state.strokeColor(for: .rectangle))
            colorLine("rectangle fill", color: state.fill)
            colorLine("arrow color", color: state.strokeColor(for: .arrow))
            colorLine("text color", color: state.strokeColor(for: .text))
            Text("Watch the zoom/undo/Copy controls while switching tools — they must not move.")
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private func colorLine(_ label: String, color: Color?) -> some View {
        HStack(spacing: 6) {
            Text("\(label):")
            if let color {
                Circle().fill(color).frame(width: 12, height: 12)
            } else {
                NoneSwatchMark().clipShape(Circle()).frame(width: 12, height: 12)
            }
            Text(PrototypeState.name(of: color)).foregroundStyle(.secondary)
        }
    }

    private var controlBar: some View {
        HStack(spacing: 16) {
            Text("Design under review: Labeled chips + Custom color (round-2 variant D)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            Toggle("Simulate selected rectangle (Select tool)", isOn: $state.simulateSelectedRectangle)
                .toggleStyle(.checkbox)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(alignment: .top) {
            Rectangle().fill(Color(nsColor: .separatorColor)).frame(height: 1)
        }
    }
}

// MARK: - Header replica (mirrors EditorHeaderView geometry; controls other than the
// tools and the modifier slot are dead stubs)

private struct ReplicaHeader: View {
    @ObservedObject var state: PrototypeState

    var body: some View {
        HStack(spacing: 12) {
            trafficLightDots
            Text("Znymok").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
            separator

            HStack(spacing: 2) {
                toolButton(.select, symbol: "cursorarrow")
                toolButton(.arrow, symbol: "arrow.up.right")
                toolButton(.rectangle, symbol: "rectangle")
                toolButton(.text, symbol: "textformat")
                toolButton(.redaction, symbol: "checkerboard.rectangle")
            }

            Spacer(minLength: 12)

            // The Contextual Modifiers slot: fixed frame so the controls to its right
            // never move as contents swap per tool.
            ModifierSlot(state: state)
                .frame(width: 280, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.secondary.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3]))
                )

            zoomStub
            HStack(spacing: 2) {
                iconStub("arrow.uturn.backward")
                iconStub("arrow.uturn.forward")
            }
            separator
            Button {} label: { Label("Copy", systemImage: "doc.on.doc") }
                .buttonStyle(.borderedProminent).tint(.editorAccent)
            Button {} label: { Label("Save", systemImage: "square.and.arrow.down") }
                .buttonStyle(.bordered)
        }
        .padding(.leading, 20)
        .padding(.trailing, 14)
        .frame(height: 52)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(nsColor: .separatorColor)).frame(height: 1)
        }
    }

    private var trafficLightDots: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 12, height: 12)
            Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 12, height: 12)
            Circle().fill(Color(red: 0.24, green: 0.79, blue: 0.25)).frame(width: 12, height: 12)
        }
    }

    private var separator: some View {
        Rectangle().fill(Color(nsColor: .separatorColor)).frame(width: 1, height: 18)
    }

    private var zoomStub: some View {
        HStack(spacing: 0) {
            iconStub("minus.magnifyingglass")
            Text("90%").font(.system(size: 12, weight: .medium)).monospacedDigit()
                .foregroundStyle(.secondary).frame(width: 48)
            iconStub("plus.magnifyingglass")
        }
    }

    private func iconStub(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 30, height: 28)
    }

    private func toolButton(_ tool: ProtoTool, symbol: String) -> some View {
        Button { state.tool = tool } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(state.tool == tool ? Color.editorAccent : .primary)
                .frame(width: 32, height: 28)
                .background(RoundedRectangle(cornerRadius: 6)
                    .fill(state.tool == tool ? Color.editorAccent.opacity(0.14) : .clear))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The slot (Labeled chips design)

private struct ModifierSlot: View {
    @ObservedObject var state: PrototypeState

    var body: some View {
        HStack(spacing: 6) {
            if let tool = state.slotTool {
                contents(for: tool)
            }
        }
        .animation(nil, value: state.tool) // swaps are instant — no sliding chrome
    }

    @ViewBuilder
    private func contents(for tool: ProtoTool) -> some View {
        switch tool {
        case .select:
            EmptyView()
        case .arrow:
            ColorChip(label: "Color", color: state.strokeColor(for: .arrow), allowsNone: false,
                      onPick: { state.stroke[.arrow] = $0 })
            slice4Stub("lineweight")
        case .rectangle:
            ColorChip(label: "Stroke", color: state.strokeColor(for: .rectangle), allowsNone: false,
                      onPick: { state.stroke[.rectangle] = $0 })
            ColorChip(label: "Fill", color: state.fill, allowsNone: true,
                      onPick: { state.fill = $0 })
            slice4Stub("lineweight")
        case .text:
            ColorChip(label: "Color", color: state.strokeColor(for: .text), allowsNone: false,
                      onPick: { state.stroke[.text] = $0 })
            slice4Stub("textformat.size")
        case .redaction:
            slice4Stub("checkerboard.shield") // mode Pixelate/Blur, Slice 4
            slice4Stub("dial.low") // strength L/M/S, Slice 4
        }
    }

    /// A dead, dimmed stand-in for a Slice 4 control — here only so the slot's frozen
    /// width is judged against its fullest eventual content.
    private func slice4Stub(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.tertiary)
            .frame(width: 26, height: 24)
            .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.04)))
            .help("Slice 4 modifier (stub)")
    }
}

/// One labeled chip: well + label + chevron, opening the swatch popover. `nil` color
/// (Fill's None) draws the checkerboard well.
private struct ColorChip: View {
    let label: String
    let color: Color?
    let allowsNone: Bool
    let onPick: (Color?) -> Void

    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            HStack(spacing: 4) {
                well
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
        .help("\(label) color")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            SwatchPopover(current: color, allowsNone: allowsNone) { picked in
                onPick(picked)
            } dismiss: {
                isPresented = false
            }
        }
    }

    private var well: some View {
        ZStack {
            if let color {
                Circle().fill(color)
            } else {
                NoneSwatchMark().clipShape(Circle())
            }
        }
        .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
        .frame(width: 15, height: 15)
    }
}

/// The popover: preset swatches (with a leading None cell for Fill), plus a "Custom"
/// well that opens the native macOS color panel. Presets stay the fast path; the
/// panel is the escape hatch.
private struct SwatchPopover: View {
    let current: Color?
    let allowsNone: Bool
    let onPick: (Color?) -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if allowsNone {
                    noneCell
                }
                ForEach(0..<4, id: \.self) { presetCell($0) }
            }
            HStack(spacing: 8) {
                ForEach(4..<8, id: \.self) { presetCell($0) }
            }
            Divider()
            HStack(spacing: 6) {
                // The native color well: opens the macOS color panel. Picking there
                // updates live; a preset or None click still dismisses instantly.
                ColorPicker("", selection: customBinding, supportsOpacity: false)
                    .labelsHidden()
                Text("Custom").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(12)
        .frame(width: allowsNone ? 168 : 140)
    }

    private var customBinding: Binding<Color> {
        Binding(get: { current ?? presetColors[0].color },
                set: { onPick($0) })
    }

    private var noneCell: some View {
        Button {
            onPick(nil)
            dismiss()
        } label: {
            NoneSwatchMark()
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
                .frame(width: 20, height: 20)
                .overlay(Circle().strokeBorder(Color.accentColor,
                                               lineWidth: current == nil ? 2 : 0).padding(-3))
        }
        .buttonStyle(.plain)
        .help("None")
    }

    private func presetCell(_ index: Int) -> some View {
        Button {
            onPick(presetColors[index].color)
            dismiss()
        } label: {
            Circle()
                .fill(presetColors[index].color)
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

/// Excalidraw's transparent affordance: a tiny checkerboard.
private struct NoneSwatchMark: View {
    var body: some View {
        Canvas { context, size in
            let cell = max(size.width / 4, 1)
            for row in 0..<Int(ceil(size.height / cell)) {
                for column in 0..<Int(ceil(size.width / cell)) where (row + column) % 2 == 0 {
                    context.fill(Path(CGRect(x: CGFloat(column) * cell, y: CGFloat(row) * cell,
                                             width: cell, height: cell)),
                                 with: .color(.gray.opacity(0.45)))
                }
            }
        }
        .background(Color.white)
    }
}
#endif
