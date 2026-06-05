import Combine
import Foundation

/// The editable annotation model — manages the annotation list, selection, active tool,
/// text-editing state, and per-tool Session Style Defaults. Independent from SwiftUI rendering.
final class AnnotationCanvas: ObservableObject {
    @Published private(set) var annotations: [Annotation] = []
    @Published private(set) var selectedID: UUID? = nil
    @Published private(set) var editingID: UUID? = nil
    @Published private(set) var activeTool: AnnotationTool = .selectMove

    private var toolStyles: [AnnotationTool: AnnotationStyle] = Dictionary(
        uniqueKeysWithValues: AnnotationTool.allCases
            .filter { $0 != .selectMove }
            .map { ($0, AnnotationStyle.default) }
    )

    private var history = EditHistory()

    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }
    var undoDepth: Int { history.undoDepth }
    var redoDepth: Int { history.redoDepth }

    // MARK: - Undo / Redo

    /// Reverts annotations to the previous snapshot. Clears selection and editing state.
    /// Returns true if there was something to undo.
    @discardableResult
    func undo() -> Bool {
        guard let previous = history.undo(current: annotations) else { return false }
        annotations = previous
        selectedID = nil
        editingID = nil
        return true
    }

    /// Reapplies a previously undone snapshot. Clears selection and editing state.
    /// Returns true if there was something to redo.
    @discardableResult
    func redo() -> Bool {
        guard let next = history.redo(current: annotations) else { return false }
        annotations = next
        selectedID = nil
        editingID = nil
        return true
    }

    // MARK: - Move / Resize lifecycle

    /// Snapshots the current state before a drag-move begins so the full move can be undone.
    func beginMove() { snapshotIfSelected() }

    /// Snapshots the current state before a resize drag begins.
    func beginResize() { snapshotIfSelected() }

    private func snapshotIfSelected() {
        guard selectedID != nil else { return }
        history.push(annotations)
    }

    var selectedAnnotation: Annotation? {
        guard let id = selectedID else { return nil }
        return annotations.first { $0.id == id }
    }

    var isEditing: Bool { editingID != nil }

    /// Effective style: selected annotation's style, or the active tool's session default.
    var currentStyle: AnnotationStyle {
        if let selected = selectedAnnotation { return selected.style }
        return toolStyles[activeTool] ?? .default
    }

    // MARK: - Annotation lifecycle

    /// Adds an annotation and selects it. Active tool is preserved (Tool Persistence).
    /// Text annotations immediately enter editing mode so the user can type right away.
    func add(_ annotation: Annotation) {
        history.push(annotations)
        annotations.append(annotation)
        selectedID = annotation.id
        if case .text = annotation.geometry {
            editingID = annotation.id
        }
    }

    func select(_ id: UUID?) {
        selectedID = id
    }

    // MARK: - Tool selection

    /// Switches active tool. Switching to a drawing tool clears object selection and ends
    /// text editing; switching to selectMove leaves the current selection intact.
    func setActiveTool(_ tool: AnnotationTool) {
        activeTool = tool
        if tool != .selectMove {
            editingID = nil
            selectedID = nil
        }
    }

    // MARK: - Text editing

    /// Begins editing a text annotation. No-op if id is not a text annotation.
    /// Pushes to history so the full text editing session can be undone as one step.
    func beginEditing(id: UUID) {
        guard let annotation = annotations.first(where: { $0.id == id }),
              case .text = annotation.geometry else { return }
        history.push(annotations)
        selectedID = id
        editingID = id
    }

    /// Ends text editing without changing the annotation content.
    func endEditing() {
        editingID = nil
    }

    /// Updates the text content of the annotation currently being edited.
    func updateText(_ content: String) {
        guard let id = editingID,
              let index = annotations.firstIndex(where: { $0.id == id }),
              case .text(let bounds, _) = annotations[index].geometry else { return }
        annotations[index].geometry = .text(bounds: bounds, content: content)
    }

    /// Handles Escape key in priority order: end text editing → clear selection → propagate.
    /// Returns true if the event was consumed; false means the caller should close the editor.
    @discardableResult
    func pressEscape() -> Bool {
        if editingID != nil {
            editingID = nil
            return true
        }
        if selectedID != nil {
            selectedID = nil
            return true
        }
        return false
    }

    // MARK: - Mutation operations

    func moveSelected(by delta: CGVector) {
        guard let id = selectedID,
              let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        annotations[index].geometry = annotations[index].geometry.moved(by: delta)
    }

    /// Removes the selected annotation and clears selection and editing state.
    func deleteSelected() {
        guard let id = selectedID else { return }
        history.push(annotations)
        if editingID == id { editingID = nil }
        annotations.removeAll { $0.id == id }
        selectedID = nil
    }

    /// Applies style to the selected annotation and updates the active tool's session default.
    func applyStyle(_ style: AnnotationStyle) {
        if let id = selectedID,
           let index = annotations.firstIndex(where: { $0.id == id }) {
            history.push(annotations)
            annotations[index].style = style
        }
        if activeTool != .selectMove {
            toolStyles[activeTool] = style
        }
    }

    // MARK: - Resizing

    /// Returns resize handles for annotations that support resizing (rect, text, blur).
    /// Arrow geometry returns an empty array — arrows expose endpoint adjustment instead.
    func resizingHandles(for id: UUID) -> [ResizingHandle] {
        guard let annotation = annotations.first(where: { $0.id == id }) else { return [] }
        return annotation.geometry.supportsResizing ? ResizingHandle.allCases : []
    }

    /// No-op if the annotation is not found or does not support resizing (e.g. arrow).
    func resizeAnnotation(id: UUID, handle: ResizingHandle, to newPoint: CGPoint) {
        guard let index = annotations.firstIndex(where: { $0.id == id }),
              let currentBounds = annotations[index].geometry.bounds else { return }
        let newBounds = Self.computeResizedBounds(bounds: currentBounds, handle: handle, to: newPoint)
        annotations[index].geometry = annotations[index].geometry.withBounds(newBounds)
    }

    /// The result is always normalized (non-negative width/height).
    static func computeResizedBounds(bounds: CGRect, handle: ResizingHandle, to newPoint: CGPoint) -> CGRect {
        var minX = bounds.minX
        var minY = bounds.minY
        var maxX = bounds.maxX
        var maxY = bounds.maxY
        switch handle {
        case .topLeft:     minX = newPoint.x; minY = newPoint.y
        case .topCenter:   minY = newPoint.y
        case .topRight:    maxX = newPoint.x; minY = newPoint.y
        case .middleLeft:  minX = newPoint.x
        case .middleRight: maxX = newPoint.x
        case .bottomLeft:  minX = newPoint.x; maxY = newPoint.y
        case .bottomCenter: maxY = newPoint.y
        case .bottomRight: maxX = newPoint.x; maxY = newPoint.y
        }
        return CGRect(
            x: min(minX, maxX), y: min(minY, maxY),
            width: abs(maxX - minX), height: abs(maxY - minY)
        )
    }

    // MARK: - Arrow endpoint adjustment

    /// Adjusts the start and/or end point of an arrow annotation. No-op if the ID is not found
    /// or the annotation is not an arrow.
    func adjustArrowEndpoints(id: UUID, start: CGPoint? = nil, end: CGPoint? = nil) {
        guard let index = annotations.firstIndex(where: { $0.id == id }),
              case .arrow(let currentStart, let currentEnd) = annotations[index].geometry else { return }
        annotations[index].geometry = .arrow(
            start: start ?? currentStart,
            end: end ?? currentEnd
        )
    }

    // MARK: - Constrained endpoint

    /// Returns a shift-constrained endpoint for arrow drawing: snaps to the nearest
    /// horizontal, vertical, or 45-degree direction from `start`.
    static func constrainedEndpoint(from start: CGPoint, to rawEnd: CGPoint, shiftHeld: Bool) -> CGPoint {
        guard shiftHeld else { return rawEnd }
        let dx = rawEnd.x - start.x
        let dy = rawEnd.y - start.y
        let absDx = abs(dx)
        let absDy = abs(dy)
        guard absDx > 0 || absDy > 0 else { return rawEnd }
        if absDx > 2 * absDy {
            return CGPoint(x: rawEnd.x, y: start.y)
        } else if absDy > 2 * absDx {
            return CGPoint(x: start.x, y: rawEnd.y)
        } else {
            let magnitude = min(absDx, absDy)
            return CGPoint(
                x: start.x + magnitude * (dx < 0 ? -1 : 1),
                y: start.y + magnitude * (dy < 0 ? -1 : 1)
            )
        }
    }
}
