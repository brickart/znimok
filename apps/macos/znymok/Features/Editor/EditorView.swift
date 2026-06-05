import AppKit
import SwiftUI

/// Root view of the Temporary Editor window: compact header + checkerboard canvas.
///
/// Debug builds append an EditorDevTools inspector strip (excluded from Release via #if DEBUG).
struct EditorView: View {
    let session: EditorSession
    /// Called when Cmd+C is pressed or Copy Image is tapped. Defaults to no-op until
    /// the Rendering/Export slice wires in the real copy action.
    var onCopyImage: () -> Void = {}
    /// Called when Cmd+S is pressed or Save PNG is tapped. Defaults to no-op until
    /// the Rendering/Export slice wires in the real save action.
    var onSavePNG: () -> Void = {}

    @StateObject private var canvas = AnnotationCanvas()
    @State private var zoomLevel: CGFloat = 1.0
    @State private var keyMonitor: Any?

    var body: some View {
        if #available(macOS 14.0, *) {
            VStack(spacing: 0) {
                EditorHeader(canvas: canvas, zoomLevel: $zoomLevel,
                             onCopyImage: onCopyImage, onSavePNG: onSavePNG)
                Divider()
                ZStack {
                    CheckerboardCanvas(image: session.image, zoomLevel: zoomLevel)
                        .gesture(arrowCreationGesture)
                    AnnotationOverlay(canvas: canvas)
                    ManualRedactionView(canvas: canvas)
                }
#if DEBUG
                EditorDevTools(session: session, zoomLevel: zoomLevel, canvas: canvas)
#endif
            }
            .frame(minWidth: 720, minHeight: 480)
            .onKeyPress(.escape) {
                canvas.pressEscape() ? .handled : .ignored
            }
            .onAppear(perform: startKeyMonitor)
            .onDisappear(perform: stopKeyMonitor)
        } else {
            // Fallback on earlier versions
        }
    }

    /// Drag gesture that creates an arrow annotation when the Arrow tool is active.
    /// Coordinates are in the local canvas view space; coordinate mapping to image
    /// space will be handled by the rendering/export slice.
    private var arrowCreationGesture: some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .local)
            .onEnded { value in
                guard canvas.activeTool == .arrow else { return }
                canvas.add(Annotation(
                    geometry: .arrow(start: value.startLocation, end: value.location),
                    style: canvas.currentStyle
                ))
            }
    }

    private func startKeyMonitor() {
        let canvasRef = canvas
        let copyFn = onCopyImage
        let saveFn = onSavePNG
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let mods = event.modifierFlags
            let isCmd = mods.contains(.command)
            let isShift = mods.contains(.shift)

            // Delete / Backspace (keyCode 51) and Forward Delete (keyCode 117):
            // only consume when not actively editing text.
            if !canvasRef.isEditing && (event.keyCode == 51 || event.keyCode == 117) {
                canvasRef.deleteSelected()
                return nil
            }

            guard let chars = event.charactersIgnoringModifiers?.lowercased() else { return event }
            switch chars {
            // Tool shortcuts — unmodified only, so Cmd+A/V/etc. pass through.
            case "v" where !isCmd: canvasRef.setActiveTool(.selectMove); return nil
            case "a" where !isCmd: canvasRef.setActiveTool(.arrow);      return nil
            case "r" where !isCmd: canvasRef.setActiveTool(.rectangle);  return nil
            case "t" where !isCmd: canvasRef.setActiveTool(.text);       return nil
            case "b" where !isCmd: canvasRef.setActiveTool(.blur);       return nil
            // Undo / Redo
            case "z" where isCmd:
                isShift ? canvasRef.redo() : canvasRef.undo()
                return nil
            // Copy Image (routes to export action)
            case "c" where isCmd:
                copyFn()
                return nil
            // Save PNG (routes to export action)
            case "s" where isCmd:
                saveFn()
                return nil
            default: return event
            }
        }
    }

    private func stopKeyMonitor() {
        guard let monitor = keyMonitor else { return }
        NSEvent.removeMonitor(monitor)
        keyMonitor = nil
    }
}
