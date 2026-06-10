import SwiftUI

/// The Temporary Editor's content: the single-row Editor Header above the checkerboard canvas, with a
/// transient export-confirmation toast. The window chrome (size, traffic-light wiring, title-bar
/// hosting) lives in `TemporaryEditorWindowController`.
struct TemporaryEditorView: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        VStack(spacing: 0) {
            EditorHeaderView(model: model)
            EditorCanvasView(captured: model.captured)
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                Text(toast)
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.primary.opacity(0.08)))
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}
