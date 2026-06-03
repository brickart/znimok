import SwiftUI

/// Renders text annotations over the canvas and handles Text tool interactions.
///
/// Sits above CheckerboardCanvas in EditorView. Text tool: tap empty space to create,
/// tap existing annotation to begin editing. SelectMove: tap annotation to select/edit.
struct AnnotationOverlay: View {
    @ObservedObject var canvas: AnnotationCanvas

    var body: some View {
        ZStack {
            // Background tap layer — creates a text annotation at the tap location when
            // the text tool is active. Annotation views rendered above intercept taps on
            // existing annotations first, so this only fires on empty canvas space.
            if canvas.activeTool == .text {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture()
                            .onEnded { value in
                                let bounds = CGRect(
                                    x: value.location.x - 80,
                                    y: value.location.y - 16,
                                    width: 160,
                                    height: 32
                                )
                                canvas.add(Annotation(
                                    geometry: .text(bounds: bounds, content: ""),
                                    style: canvas.currentStyle
                                ))
                            }
                    )
            }

            ForEach(canvas.annotations) { annotation in
                if case .text(let bounds, let content) = annotation.geometry {
                    TextAnnotationRow(
                        canvas: canvas,
                        annotation: annotation,
                        bounds: bounds,
                        content: content
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Single text annotation view

private struct TextAnnotationRow: View {
    @ObservedObject var canvas: AnnotationCanvas
    let annotation: Annotation
    let bounds: CGRect
    let content: String

    @State private var prevTranslation: CGSize = .zero
    @FocusState private var focused: Bool

    var isEditing: Bool { canvas.editingID == annotation.id }
    var isSelected: Bool { canvas.selectedID == annotation.id }

    var body: some View {
        Group {
            if isEditing {
                editingView
            } else {
                displayView
            }
        }
        .position(x: bounds.midX, y: bounds.midY)
    }

    private var editingView: some View {
        TextField("", text: Binding(
            get: { content },
            set: { canvas.updateText($0) }
        ))
        .focused($focused)
        .textFieldStyle(.plain)
        .font(.system(size: annotation.style.textSize.annotationPointSize))
        .foregroundStyle(annotation.style.color.swatchColor)
        .padding(4)
        .frame(width: bounds.width, height: bounds.height)
        .background(Color.white.opacity(0.01))
        .overlay(
            RoundedRectangle(cornerRadius: 2)
                .strokeBorder(Color.accentColor, lineWidth: 1.5)
        )
        .onAppear { focused = true }
    }

    private var displayView: some View {
        Text(content.isEmpty ? " " : content)
            .font(.system(size: annotation.style.textSize.annotationPointSize))
            .foregroundStyle(annotation.style.color.swatchColor)
            .padding(4)
            .frame(width: bounds.width, height: bounds.height, alignment: .leading)
            .overlay(
                RoundedRectangle(cornerRadius: 2)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                canvas.beginEditing(id: annotation.id)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        canvas.select(annotation.id)
                        let delta = CGVector(
                            dx: value.translation.width - prevTranslation.width,
                            dy: value.translation.height - prevTranslation.height
                        )
                        canvas.moveSelected(by: delta)
                        prevTranslation = value.translation
                    }
                    .onEnded { _ in
                        prevTranslation = .zero
                    }
            )
    }
}

// MARK: - Rendering helpers

private extension TextSize {
    var annotationPointSize: CGFloat {
        switch self {
        case .small:  return 14
        case .medium: return 18
        case .large:  return 24
        }
    }
}
