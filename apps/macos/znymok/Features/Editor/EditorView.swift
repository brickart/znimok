import AppKit
import SwiftUI

/// Root view of the Temporary Editor window: compact header + checkerboard canvas.
///
/// Debug builds append an EditorDevTools inspector strip (excluded from Release via #if DEBUG).
struct EditorView: View {
    let session: EditorSession
    @StateObject private var canvas = AnnotationCanvas()
    @State private var zoomLevel: CGFloat = 1.0
    @State private var isArrowDragActive = false
    @State private var keyMonitor: Any?

    var body: some View {
        VStack(spacing: 0) {
            EditorHeader(canvas: canvas, zoomLevel: $zoomLevel)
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
    }

    /// Drag gesture that creates an arrow annotation when the Arrow tool is active.
    /// Coordinates are in the local canvas view space; coordinate mapping to image
    /// space will be handled by the rendering/export slice.
    private var arrowCreationGesture: some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .local)
            .onChanged { _ in
                guard !isArrowDragActive, canvas.activeTool == .arrow else { return }
                isArrowDragActive = true
            }
            .onEnded { value in
                defer { isArrowDragActive = false }
                guard canvas.activeTool == .arrow, isArrowDragActive else { return }
                canvas.add(Annotation(
                    geometry: .arrow(start: value.startLocation, end: value.location),
                    style: canvas.currentStyle
                ))
            }
    }

    private func startKeyMonitor() {
        let canvasRef = canvas
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let chars = event.charactersIgnoringModifiers?.lowercased() else { return event }
            switch chars {
            case "b": canvasRef.setActiveTool(.blur);       return nil
            case "v": canvasRef.setActiveTool(.selectMove); return nil
            case "a": canvasRef.setActiveTool(.arrow);      return nil
            case "r": canvasRef.setActiveTool(.rectangle);  return nil
            case "t": canvasRef.setActiveTool(.text);       return nil
            default:  return event
            }
        }
    }

    private func stopKeyMonitor() {
        guard let monitor = keyMonitor else { return }
        NSEvent.removeMonitor(monitor)
        keyMonitor = nil
    }
}
