import Combine
import Foundation

/// The editable annotation model — manages the annotation list, selection, active tool,
/// and per-tool Session Style Defaults. Independent from SwiftUI rendering.
final class AnnotationCanvas: ObservableObject {
    @Published private(set) var annotations: [Annotation] = []
    @Published private(set) var selectedID: UUID? = nil
    @Published private(set) var activeTool: AnnotationTool = .selectMove

    private var toolStyles: [AnnotationTool: AnnotationStyle] = {
        var styles: [AnnotationTool: AnnotationStyle] = [:]
        for tool in AnnotationTool.allCases where tool != .selectMove {
            styles[tool] = .default
        }
        return styles
    }()

    var selectedAnnotation: Annotation? {
        guard let id = selectedID else { return nil }
        return annotations.first { $0.id == id }
    }

    /// Effective style: selected annotation's style, or the active tool's session default.
    var currentStyle: AnnotationStyle {
        if let selected = selectedAnnotation { return selected.style }
        return toolStyles[activeTool] ?? .default
    }

    // MARK: - Annotation lifecycle

    /// Adds an annotation and selects it. Active tool is preserved (Tool Persistence).
    func add(_ annotation: Annotation) {
        annotations.append(annotation)
        selectedID = annotation.id
    }

    func select(_ id: UUID?) {
        selectedID = id
    }

    // MARK: - Tool selection

    /// Switches active tool. Switching to a drawing tool clears object selection;
    /// switching to selectMove leaves the current selection intact.
    func setActiveTool(_ tool: AnnotationTool) {
        activeTool = tool
        if tool != .selectMove {
            selectedID = nil
        }
    }

    // MARK: - Mutation operations

    func moveSelected(by delta: CGVector) {
        guard let id = selectedID,
              let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        annotations[index].geometry = annotations[index].geometry.moved(by: delta)
    }

    /// Removes the selected annotation and clears selection. No-op when nothing is selected.
    func deleteSelected() {
        guard let id = selectedID else { return }
        annotations.removeAll { $0.id == id }
        selectedID = nil
    }

    /// Applies style to the selected annotation and updates the active tool's session default.
    func applyStyle(_ style: AnnotationStyle) {
        if let id = selectedID,
           let index = annotations.firstIndex(where: { $0.id == id }) {
            annotations[index].style = style
        }
        if activeTool != .selectMove {
            toolStyles[activeTool] = style
        }
    }

    // MARK: - Resizing-ready state

    /// Returns resize handles for annotations that support resizing (rect, text, blur).
    /// Arrow geometry returns an empty array — arrows expose endpoint adjustment instead.
    func resizingHandles(for id: UUID) -> [ResizingHandle] {
        guard let annotation = annotations.first(where: { $0.id == id }) else { return [] }
        return annotation.geometry.supportsResizing ? ResizingHandle.allCases : []
    }
}
