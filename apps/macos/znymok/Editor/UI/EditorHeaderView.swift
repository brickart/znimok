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

            Text("Znymok")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .allowsHitTesting(false)

            separator

            HStack(spacing: 2) {
                toolButton(.select, symbol: "cursorarrow", help: "Select")
                toolButton(.arrow, symbol: "arrow.up.right", help: "Arrow")
                toolButton(.rectangle, symbol: "rectangle", help: "Rectangle")
                toolButton(.text, symbol: "textformat", help: "Text")
                // Manual Redaction: labeled Blur (the familiar name) though the effect is Pixelate —
                // it communicates stronger hiding (CONTEXT.md "Manual Redaction").
                toolButton(.redaction, symbol: "checkerboard.rectangle", help: "Blur")
            }

            Spacer(minLength: 12)

            // Contextual-style placeholder — Layer 4 fills this with the real styling controls.
            Circle()
                .fill(Color.editorAccent)
                .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1))
                .frame(width: 15, height: 15)
                .accessibilityHidden(true)
                .allowsHitTesting(false)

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
