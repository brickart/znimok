#if DEBUG
import AppKit
import SwiftUI

// =====================================================================================
// PROTOTYPE — THROWAWAY. DO NOT WIRE, DO NOT SHIP, DELETE AFTER THE HITL REVIEW.
//
// Question this prototype answers (issue #45 HITL gate): what should the **Contextual
// Modifiers** slot look like in the frozen Editor Header row — the swatch control's
// look (popover vs inline), and how the slot's contents swap per tool without the
// header reflowing?
//
// Run it:   ZNYMOK_PROTOTYPE=modifier-slot <path-to>/Znymok.app/Contents/MacOS/Znymok
//
// Three variants, switchable from the floating bar at the bottom:
//   A  Well + grid popover   — one round color well, click opens a 2×4 swatch grid
//   B  Inline swatch row     — all presets always visible in the header, no popover
//   C  Chip + row popover    — a labeled "Color" capsule chip, click opens one row
//
// The header replica freezes the slot's frame per variant; switching tools (including
// Select with nothing selected → empty slot) must not move the zoom/undo/export
// controls. Disabled stubs stand in for the Slice 4 modifiers (stroke width, fill,
// text size, redaction mode/strength) so placement is judged against the *fullest*
// eventual slot content, not just the color well.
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
            contentRect: NSRect(x: 0, y: 0, width: 980, height: 560),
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
    case wellPopover = "A · Well + grid popover"
    case inlineRow = "B · Inline swatch row"
    case chipPopover = "C · Chip + row popover"
    var id: String { rawValue }
}

private enum ProtoTool: String, CaseIterable {
    case select, arrow, rectangle, text, redaction
}

/// The preset palette the swatch control offers. Final palette is a wiring decision;
/// these eight exist to judge the control's look, starting from the Default Annotation
/// Style orange-red.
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
    @Published var variant: SlotVariant = .wellPopover
    @Published var tool: ProtoTool = .arrow
    /// Simulates "Select tool active with a rectangle selected" — the slot then shows the
    /// selected object's modifiers instead of being empty.
    @Published var simulateSelectedRectangle = false
    /// Per-tool session color (last-used-wins preview): index into `presetColors`.
    @Published var colorIndex: [ProtoTool: Int] = [.arrow: 0, .rectangle: 0, .text: 0]

    /// The tool whose modifiers the slot currently shows, or nil for an empty slot.
    var slotTool: ProtoTool? {
        if tool == .select { return simulateSelectedRectangle ? .rectangle : nil }
        return tool
    }

    func color(for tool: ProtoTool) -> Color {
        presetColors[colorIndex[tool] ?? 0].color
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
        .frame(minWidth: 900, minHeight: 480)
    }

    /// Surface the full relevant state after every action, so the reviewer sees exactly
    /// what a pick changed (which tool's session color, what the slot is bound to).
    private var stateReadout: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("State").font(.headline)
            Text("Active tool: \(state.tool.rawValue)")
            Text("Slot shows: \(state.slotTool?.rawValue ?? "— empty (Select, nothing selected)")")
            ForEach([ProtoTool.arrow, .rectangle, .text], id: \.self) { tool in
                HStack(spacing: 6) {
                    Text("\(tool.rawValue) session color:")
                    Circle().fill(state.color(for: tool)).frame(width: 12, height: 12)
                    Text(presetColors[state.colorIndex[tool] ?? 0].name).foregroundStyle(.secondary)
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
            .frame(maxWidth: 560)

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
                .frame(width: state.variant == .inlineRow ? 280 : 200, height: 28)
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

// MARK: - The slot variants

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
            colorControl(for: .arrow)
            slice4Stub("lineweight")
        case .rectangle:
            colorControl(for: .rectangle)
            slice4Stub("square.dashed") // fill (None + swatches), Slice 4
            slice4Stub("lineweight")
        case .text:
            colorControl(for: .text)
            slice4Stub("textformat.size")
        case .redaction:
            slice4Stub("checkerboard.shield") // mode Pixelate/Blur, Slice 4
            slice4Stub("dial.low") // strength L/M/S, Slice 4
        }
    }

    @ViewBuilder
    private func colorControl(for tool: ProtoTool) -> some View {
        switch state.variant {
        case .wellPopover:
            SwatchPopoverButton(state: state, tool: tool, columns: 4, labeled: false)
        case .inlineRow:
            InlineSwatchRow(state: state, tool: tool)
        case .chipPopover:
            SwatchPopoverButton(state: state, tool: tool, columns: 8, labeled: true)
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

/// Variants A & C: a clickable control that opens a swatch popover. A is a bare round
/// well + chevron with a 2×4 grid; C is a labeled "Color" capsule chip with one 8-wide row.
private struct SwatchPopoverButton: View {
    @ObservedObject var state: PrototypeState
    let tool: ProtoTool
    let columns: Int
    let labeled: Bool

    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            HStack(spacing: 4) {
                well
                if labeled {
                    Text("Color").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, labeled ? 8 : 4)
            .frame(height: 24)
            .background(
                Capsule().fill(Color.primary.opacity(labeled ? 0.06 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            SwatchGrid(state: state, tool: tool, columns: columns) { isPresented = false }
                .padding(10)
        }
    }

    private var well: some View {
        Circle()
            .fill(state.color(for: tool))
            .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1))
            .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
            .frame(width: 15, height: 15)
    }
}

private struct SwatchGrid: View {
    @ObservedObject var state: PrototypeState
    let tool: ProtoTool
    let columns: Int
    let onPick: () -> Void

    var body: some View {
        let rows = stride(from: 0, to: presetColors.count, by: columns).map { start in
            Array(start..<min(start + columns, presetColors.count))
        }
        VStack(spacing: 8) {
            ForEach(rows, id: \.first) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { index in
                        swatch(index)
                    }
                }
            }
        }
    }

    private func swatch(_ index: Int) -> some View {
        let isCurrent = (state.colorIndex[tool] ?? 0) == index
        return Button {
            state.colorIndex[tool] = index
            onPick()
        } label: {
            Circle()
                .fill(presetColors[index].color)
                .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
                .frame(width: 20, height: 20)
                .overlay(
                    Circle().strokeBorder(Color.accentColor, lineWidth: isCurrent ? 2 : 0)
                        .padding(-3))
        }
        .buttonStyle(.plain)
        .help(presetColors[index].name)
    }
}

/// Variant B: every preset visible inline in the header — zero clicks to see the
/// palette, at the cost of permanent width.
private struct InlineSwatchRow: View {
    @ObservedObject var state: PrototypeState
    let tool: ProtoTool

    var body: some View {
        HStack(spacing: 5) {
            ForEach(presetColors.indices, id: \.self) { index in
                let isCurrent = (state.colorIndex[tool] ?? 0) == index
                Button { state.colorIndex[tool] = index } label: {
                    Circle()
                        .fill(presetColors[index].color)
                        .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.5))
                        .frame(width: 13, height: 13)
                        .overlay(
                            Circle().strokeBorder(Color.accentColor, lineWidth: isCurrent ? 2 : 0)
                                .padding(-2.5))
                }
                .buttonStyle(.plain)
                .help(presetColors[index].name)
            }
        }
    }
}
#endif
