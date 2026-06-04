import SwiftUI

/// Root view of the Temporary Editor window: compact header + checkerboard canvas.
///
/// Debug builds append an EditorDevTools inspector strip (excluded from Release via #if DEBUG).
struct EditorView: View {
    let session: EditorSession
    @State private var zoomLevel: CGFloat = 1.0
    @StateObject private var canvas = AnnotationCanvas()

    var body: some View {
        VStack(spacing: 0) {
            EditorHeader(zoomLevel: $zoomLevel, canvas: canvas)
            Divider()
            CheckerboardCanvas(image: session.image, zoomLevel: zoomLevel)
                .gesture(arrowCreationGesture)
            #if DEBUG
            EditorDevTools(session: session, zoomLevel: zoomLevel)
            #endif
        }
        .frame(minWidth: 720, minHeight: 480)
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
}
