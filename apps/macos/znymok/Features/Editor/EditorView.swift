import SwiftUI

/// Root view of the Temporary Editor window: compact header + checkerboard canvas.
///
/// Debug builds append an EditorDevTools inspector strip (excluded from Release via #if DEBUG).
struct EditorView: View {
    let session: EditorSession
    @State private var zoomLevel: CGFloat = 1.0
    @StateObject private var canvas = AnnotationCanvas()
    @State private var isArrowDragActive = false

    var body: some View {
        VStack(spacing: 0) {
            EditorHeader(zoomLevel: $zoomLevel, canvas: canvas)
            Divider()
            CheckerboardCanvas(image: session.image, zoomLevel: zoomLevel)
                .overlay(AnnotationOverlay(canvas: canvas))
                .gesture(arrowCreationGesture)
            #if DEBUG
            EditorDevTools(session: session, zoomLevel: zoomLevel)
            #endif
        }
        .frame(minWidth: 720, minHeight: 480)
        .onKeyPress(.escape) {
            canvas.pressEscape() ? .handled : .ignored
        }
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
}
