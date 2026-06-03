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
                .overlay(AnnotationOverlay(canvas: canvas))
            #if DEBUG
            EditorDevTools(session: session, zoomLevel: zoomLevel)
            #endif
        }
        .frame(minWidth: 720, minHeight: 480)
        .onKeyPress(.escape) {
            canvas.pressEscape() ? .handled : .ignored
        }
    }
}
