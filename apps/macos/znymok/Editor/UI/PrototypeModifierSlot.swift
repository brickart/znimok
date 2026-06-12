#if DEBUG
import AppKit
import SwiftUI

// =====================================================================================
// PROTOTYPE — THROWAWAY. DO NOT WIRE, DO NOT SHIP, DELETE AFTER THE HITL REVIEW.
//
// Question this prototype answers (issue #45 HITL gate, round 2): variant A (a round
// color well opening a grid popover) is approved for the single-color tools — but how
// do the Rectangle tool's TWO colors (stroke + fill/background) appear in the slot?
// Reference: Excalidraw separates "Stroke" and "Background" into two labeled swatch
// rows and shows transparent as a checkerboard swatch.
//
// Run it:   ZNYMOK_PROTOTYPE=modifier-slot <path-to>/Znymok.app/Contents/MacOS/Znymok
//
// Four variants, switchable from the floating bar at the bottom (the prototype opens
// on the Rectangle tool, where the variants actually differ — Arrow/Text always use
// the approved single A-well):
//   A  Two wells           — a stroke RING well + a fill DOT well, each with its own
//                            grid popover (fill grid leads with None)
//   B  Combined well       — one well drawing both (ring = stroke, center = fill);
//                            its popover has labeled Stroke / Background sections,
//                            Excalidraw-style
//   C  Overlapping pair    — Photoshop-style fg/bg: stroke square front-left, fill
//                            square back-right, click either
//   D  Labeled chips       — explicit "Stroke" and "Fill" capsule chips side by side
//
// The slot frame stays frozen per variant; switching tools (Select with nothing
// selected → empty slot) must not move the zoom/undo/export controls. Dimmed stubs
// stand in for the remaining Slice 4 modifiers (stroke width, text size, redaction
// mode/strength).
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

private enum SlotVariant: String, CaseIterable, Identifiable {
    case twoWells = "A · Two wells"
    case combinedWell = "B · Combined well"
    case overlappingPair = "C · Overlapping pair"
    case labeledChips = "D · Labeled chips"
    var id: String { rawValue }
}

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
    @Published var variant: SlotVariant = .twoWells
    /// Opens on Rectangle — the tool where the variants actually differ.
    @Published var tool: ProtoTool = .rectangle
    /// Simulates "Select tool active with a rectangle selected" — the slot then shows the
    /// selected object's modifiers instead of being empty.
    @Published var simulateSelectedRectangle = false
    /// Per-tool stroke color (last-used-wins preview): index into `presetColors`.
    @Published var strokeIndex: [ProtoTool: Int] = [.arrow: 0, .rectangle: 0, .text: 0]
    /// Rectangle Fill: index into `presetColors`, or nil for the None option.
    @Published var fillIndex: Int? = nil

    /// The tool whose modifiers the slot currently shows, or nil for an empty slot.
    var slotTool: ProtoTool? {
        if tool == .select { return simulateSelectedRectangle ? .rectangle : nil }
        return tool
    }

    func strokeColor(for tool: ProtoTool) -> Color {
        presetColors[strokeIndex[tool] ?? 0].color
    }

    var fillColor: Color? {
        fillIndex.map { presetColors[$0].color }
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
            HStack(spacing: 6) {
                Text("rectangle stroke:")
                Circle().fill(state.strokeColor(for: .rectangle)).frame(width: 12, height: 12)
                Text(presetColors[state.strokeIndex[.rectangle] ?? 0].name).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                Text("rectangle fill:")
                if let fill = state.fillColor {
                    Circle().fill(fill).frame(width: 12, height: 12)
                    Text(presetColors[state.fillIndex!].name).foregroundStyle(.secondary)
                } else {
                    NoneSwatchMark().frame(width: 12, height: 12)
                    Text("None").foregroundStyle(.secondary)
                }
            }
            ForEach([ProtoTool.arrow, .text], id: \.self) { tool in
                HStack(spacing: 6) {
                    Text("\(tool.rawValue) color:")
                    Circle().fill(state.strokeColor(for: tool)).frame(width: 12, height: 12)
                    Text(presetColors[state.strokeIndex[tool] ?? 0].name).foregroundStyle(.secondary)
                }
            }
            Text("Watch the zoom/undo/Copy controls while switching tools — they must not move.")
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private var controlBar: some View {
        HStack(spacing: 16) {
            Picker("Variant", selection: $state.variant) {
                ForEach(SlotVariant.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 620)

            Toggle("Simulate selected rectangle (Select tool)", isOn: $state.simulateSelectedRectangle)
                .toggleStyle(.checkbox)
        }
        .padding(12)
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

            // The Contextual Modifiers slot under review: fixed frame per variant so the
            // controls to its right never move as contents swap.
            ModifierSlot(state: state)
                .frame(width: state.variant == .labeledChips ? 280 : 220, height: 28)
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

// MARK: - The slot

private struct ModifierSlot: View {
    @ObservedObject var state: PrototypeState

    var body: some View {
        HStack(spacing: 8) {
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
            // The approved variant A single well, in every variant.
            SingleWellButton(state: state, tool: .arrow)
            slice4Stub("lineweight")
        case .rectangle:
            rectangleColors
            slice4Stub("lineweight")
        case .text:
            SingleWellButton(state: state, tool: .text)
            slice4Stub("textformat.size")
        case .redaction:
            slice4Stub("checkerboard.shield") // mode Pixelate/Blur, Slice 4
            slice4Stub("dial.low") // strength L/M/S, Slice 4
        }
    }

    /// The two-color (stroke + fill) representation under review.
    @ViewBuilder
    private var rectangleColors: some View {
        switch state.variant {
        case .twoWells:
            TwoWells(state: state)
        case .combinedWell:
            CombinedWell(state: state)
        case .overlappingPair:
            OverlappingPair(state: state)
        case .labeledChips:
            LabeledChips(state: state)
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

// MARK: - Wells (the swatch glyphs)

/// A filled round well — a picked color, or the None checkerboard when `color` is nil.
private struct FillDot: View {
    let color: Color?

    var body: some View {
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

/// A hollow ring well — reads as "this is the OUTLINE color", distinct from a fill dot.
private struct StrokeRing: View {
    let color: Color

    var body: some View {
        Circle()
            .strokeBorder(color, lineWidth: 4)
            .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
            .frame(width: 15, height: 15)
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

// MARK: - Shared popover grids

/// The approved variant A: 2×4 grid of stroke swatches in a popover.
private struct StrokeGrid: View {
    @ObservedObject var state: PrototypeState
    let tool: ProtoTool
    let onPick: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach([Array(0..<4), Array(4..<8)], id: \.first) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { index in
                        SwatchCell(color: presetColors[index].color,
                                   name: presetColors[index].name,
                                   isCurrent: (state.strokeIndex[tool] ?? 0) == index) {
                            state.strokeIndex[tool] = index
                            onPick()
                        }
                    }
                }
            }
        }
        .padding(10)
    }
}

/// The fill picker: a leading None cell, then the presets.
private struct FillGrid: View {
    @ObservedObject var state: PrototypeState
    let onPick: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                noneCell
                ForEach(0..<3, id: \.self) { cell($0) }
            }
            HStack(spacing: 8) {
                ForEach(3..<8, id: \.self) { cell($0) }
            }
        }
        .padding(10)
    }

    private var noneCell: some View {
        Button {
            state.fillIndex = nil
            onPick()
        } label: {
            NoneSwatchMark()
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
                .frame(width: 20, height: 20)
                .overlay(Circle().strokeBorder(Color.accentColor,
                                               lineWidth: state.fillIndex == nil ? 2 : 0).padding(-3))
        }
        .buttonStyle(.plain)
        .help("None")
    }

    private func cell(_ index: Int) -> some View {
        SwatchCell(color: presetColors[index].color,
                   name: presetColors[index].name,
                   isCurrent: state.fillIndex == index) {
            state.fillIndex = index
            onPick()
        }
    }
}

private struct SwatchCell: View {
    let color: Color
    let name: String
    let isCurrent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(color)
                .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
                .frame(width: 20, height: 20)
                .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: isCurrent ? 2 : 0)
                    .padding(-3))
        }
        .buttonStyle(.plain)
        .help(name)
    }
}

/// The approved single-color control (variant A of round 1): well + chevron → grid.
private struct SingleWellButton: View {
    @ObservedObject var state: PrototypeState
    let tool: ProtoTool

    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            HStack(spacing: 4) {
                FillDot(color: state.strokeColor(for: tool))
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            .frame(height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            StrokeGrid(state: state, tool: tool) { isPresented = false }
        }
    }
}

// MARK: - Variant A · Two wells

/// Stroke as a ring well, fill as a dot well, side by side — each its own popover.
private struct TwoWells: View {
    @ObservedObject var state: PrototypeState

    @State private var strokePresented = false
    @State private var fillPresented = false

    var body: some View {
        HStack(spacing: 6) {
            Button { strokePresented.toggle() } label: {
                HStack(spacing: 4) {
                    StrokeRing(color: state.strokeColor(for: .rectangle))
                    chevron
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Stroke color")
            .popover(isPresented: $strokePresented, arrowEdge: .bottom) {
                StrokeGrid(state: state, tool: .rectangle) { strokePresented = false }
            }

            Button { fillPresented.toggle() } label: {
                HStack(spacing: 4) {
                    FillDot(color: state.fillColor)
                    chevron
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Fill")
            .popover(isPresented: $fillPresented, arrowEdge: .bottom) {
                FillGrid(state: state) { fillPresented = false }
            }
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
            .foregroundStyle(.secondary)
    }
}

// MARK: - Variant B · Combined well (Excalidraw-style sectioned popover)

/// One well drawing both colors — ring = stroke, center = fill — opening a single
/// popover with labeled Stroke / Background sections, like Excalidraw's side panel
/// condensed into a popover.
private struct CombinedWell: View {
    @ObservedObject var state: PrototypeState

    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            HStack(spacing: 4) {
                ZStack {
                    if let fill = state.fillColor {
                        Circle().fill(fill).frame(width: 9, height: 9)
                    } else {
                        NoneSwatchMark().clipShape(Circle()).frame(width: 9, height: 9)
                    }
                    Circle().strokeBorder(state.strokeColor(for: .rectangle), lineWidth: 3.5)
                        .frame(width: 17, height: 17)
                }
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            .frame(height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Stroke & fill")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Stroke").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach(0..<8, id: \.self) { index in
                        SwatchCell(color: presetColors[index].color,
                                   name: presetColors[index].name,
                                   isCurrent: (state.strokeIndex[.rectangle] ?? 0) == index) {
                            state.strokeIndex[.rectangle] = index
                        }
                    }
                }
                Divider()
                Text("Background").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button {
                        state.fillIndex = nil
                    } label: {
                        NoneSwatchMark()
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
                            .frame(width: 20, height: 20)
                            .overlay(Circle().strokeBorder(Color.accentColor,
                                                           lineWidth: state.fillIndex == nil ? 2 : 0)
                                .padding(-3))
                    }
                    .buttonStyle(.plain)
                    .help("None")
                    ForEach(0..<8, id: \.self) { index in
                        SwatchCell(color: presetColors[index].color,
                                   name: presetColors[index].name,
                                   isCurrent: state.fillIndex == index) {
                            state.fillIndex = index
                        }
                    }
                }
            }
            .padding(12)
        }
    }
}

// MARK: - Variant C · Overlapping pair (Photoshop fg/bg)

/// Stroke square front-left, fill square back-right — the classic foreground/background
/// metaphor. Click either square for its picker.
private struct OverlappingPair: View {
    @ObservedObject var state: PrototypeState

    @State private var strokePresented = false
    @State private var fillPresented = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Back-right: fill.
            Button { fillPresented.toggle() } label: {
                ZStack {
                    if let fill = state.fillColor {
                        RoundedRectangle(cornerRadius: 3).fill(fill)
                    } else {
                        NoneSwatchMark().clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.black.opacity(0.2), lineWidth: 0.5))
                .frame(width: 13, height: 13)
            }
            .buttonStyle(.plain)
            .help("Fill")
            .offset(x: 8, y: 8)
            .popover(isPresented: $fillPresented, arrowEdge: .bottom) {
                FillGrid(state: state) { fillPresented = false }
            }

            // Front-left: stroke, with a punched-out center so it reads as an outline.
            Button { strokePresented.toggle() } label: {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(state.strokeColor(for: .rectangle), lineWidth: 4)
                    .background(RoundedRectangle(cornerRadius: 3).fill(Color(nsColor: .windowBackgroundColor)))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.black.opacity(0.2), lineWidth: 0.5))
                    .frame(width: 13, height: 13)
            }
            .buttonStyle(.plain)
            .help("Stroke color")
            .popover(isPresented: $strokePresented, arrowEdge: .bottom) {
                StrokeGrid(state: state, tool: .rectangle) { strokePresented = false }
            }
        }
        .frame(width: 23, height: 23)
    }
}

// MARK: - Variant D · Labeled chips

/// Most explicit: "Stroke" and "Fill" capsule chips, each well + label + chevron.
private struct LabeledChips: View {
    @ObservedObject var state: PrototypeState

    @State private var strokePresented = false
    @State private var fillPresented = false

    var body: some View {
        HStack(spacing: 6) {
            chip(label: "Stroke", isPresented: $strokePresented) {
                StrokeRing(color: state.strokeColor(for: .rectangle))
            } popover: {
                StrokeGrid(state: state, tool: .rectangle) { strokePresented = false }
            }
            chip(label: "Fill", isPresented: $fillPresented) {
                FillDot(color: state.fillColor)
            } popover: {
                FillGrid(state: state) { fillPresented = false }
            }
        }
    }

    private func chip(label: String, isPresented: Binding<Bool>,
                      @ViewBuilder well: () -> some View,
                      @ViewBuilder popover: @escaping () -> some View) -> some View {
        Button { isPresented.wrappedValue.toggle() } label: {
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
        .popover(isPresented: isPresented, arrowEdge: .bottom, content: popover)
    }
}
#endif
