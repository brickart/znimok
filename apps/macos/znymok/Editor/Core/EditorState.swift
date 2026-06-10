import CoreGraphics

/// The editor's pure interaction engine (ADR 0004, ADR 0007): the active tool, the ordered
/// annotation collection in **Stacking Order**, the current single selection, the in-progress drag,
/// and the Edit History. It is driven entirely by image-space pointer gestures and intents, so the
/// whole engine is unit-testable without a window.
///
/// Pointer gestures are three calls — `pointerDown` / `pointerDrag` / `pointerUp` — in image pixels.
/// One gesture is one undoable mutation: the live annotation array changes during the drag for
/// immediate feedback, and history is pushed once on `pointerUp` (or on `deleteSelection`). A drag
/// that produces nothing meaningful (a click with no movement, or a sub-threshold new rectangle) is
/// discarded without polluting history — the same silent-cancel instinct as Region Capture.
struct EditorState {
    /// The MVP Toolset entries. Only Select/Move and Rectangle are live in Slice 2; Arrow/Text are
    /// present so the tool model and header don't change shape when those slices land.
    enum Tool: CaseIterable {
        case select, arrow, rectangle, text
    }

    private(set) var tool: Tool = .select
    /// Back-to-front: the last element is the topmost annotation (newest on top).
    private(set) var annotations: [Annotation] = []
    private(set) var selection: Annotation.ID?

    private var drag: Drag?
    private var history = EditHistory<[Annotation]>([])

    /// A new rectangle smaller than this (in image pixels, either dimension) is treated as a stray
    /// click and discarded on mouse-up rather than committed.
    private let minimumNewRectangle: CGFloat = 3

    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }

    /// The currently selected annotation, if any — the canvas uses it to draw the selection overlay
    /// and resize handles.
    var selectedAnnotation: Annotation? {
        guard let selection else { return nil }
        return annotations.first { $0.id == selection }
    }

    // MARK: - Tool selection

    /// Switch the active tool (header click or V/A/R/T). Selecting a tool never clears the current
    /// selection, so you can pick Select and immediately keep working with what's already chosen.
    mutating func selectTool(_ tool: Tool) {
        self.tool = tool
    }

    // MARK: - Pointer gestures (image-pixel space)

    /// Begin a gesture at `point`. `handleRadius` is the grab tolerance for resize handles in image
    /// pixels (the canvas derives it from the on-screen handle size via the `CanvasTransform`).
    mutating func pointerDown(at point: CGPoint, handleRadius: CGFloat = 0) {
        // A selected rectangle's resize handles win first under any tool, so you can fine-tune the box
        // you just drew without leaving the Rectangle tool, and resize even where a handle overlaps
        // another annotation.
        if let selected = selectedAnnotation,
           let handle = AnnotationHitTesting.handle(of: selected, at: point, radius: handleRadius) {
            drag = .resizing(id: selected.id, handle: handle, original: selected.shape.boundingRect)
            return
        }

        switch tool {
        case .select:
            // Select/Move: pick the topmost annotation under the cursor and start moving it; empty
            // space clears the selection.
            if let id = AnnotationHitTesting.topmost(in: annotations, at: point),
               let annotation = annotations.first(where: { $0.id == id }) {
                selection = id
                drag = .moving(id: id, start: point, original: annotation.shape.boundingRect)
            } else {
                selection = nil
            }

        case .rectangle:
            // A Rectangle-tool drag always draws a fresh box — even when it begins inside an existing
            // one (a small box inside a highlighted region is a common screenshot need). Moving an
            // existing box is the Select/Move tool's job. The new box sits on top (newest on top) and
            // becomes selected so its handles are immediately grabbable.
            let annotation = Annotation(id: Annotation.ID(),
                                        shape: .rectangle(CGRect(origin: point, size: .zero)),
                                        style: .default)
            annotations.append(annotation)
            selection = annotation.id
            drag = .creating(id: annotation.id, origin: point)

        case .arrow, .text:
            // Not live until Slices 3–4.
            break
        }
    }

    /// Continue the active gesture to `point`, updating the live annotation for immediate feedback.
    mutating func pointerDrag(to point: CGPoint) {
        switch drag {
        case .creating(let id, let origin):
            setShape(id, .rectangle(Self.standardRect(from: origin, to: point)))
        case .moving(let id, let start, let original):
            let moved = original.offsetBy(dx: point.x - start.x, dy: point.y - start.y)
            setShape(id, .rectangle(moved))
        case .resizing(let id, let handle, let original):
            setShape(id, .rectangle(handle.resizing(original, to: point)))
        case nil:
            break
        }
    }

    /// Finish the active gesture. Commits a real change to Edit History, or silently discards a
    /// no-op (an unmoved click) or a sub-threshold new rectangle.
    mutating func pointerUp(at point: CGPoint) {
        defer { drag = nil }
        guard let drag else { return }

        switch drag {
        case .creating(let id, let origin):
            let rect = Self.standardRect(from: origin, to: point)
            if rect.width < minimumNewRectangle || rect.height < minimumNewRectangle {
                annotations.removeAll { $0.id == id }
                selection = nil
            } else {
                setShape(id, .rectangle(rect))
                commit()
            }
        case .moving(let id, _, let original), .resizing(let id, _, let original):
            // Push only if the geometry actually changed (a plain click should not stack history).
            if annotations.first(where: { $0.id == id })?.shape.boundingRect != original {
                commit()
            }
        }
    }

    // MARK: - Delete & history

    /// Delete the selected annotation (Delete/Backspace). No-op when nothing is selected.
    mutating func deleteSelection() {
        guard let selection else { return }
        annotations.removeAll { $0.id == selection }
        self.selection = nil
        commit()
    }

    /// Reverse the last committed mutation. Selection is dropped if it pointed at an annotation the
    /// undo removed.
    mutating func undo() {
        guard history.canUndo else { return }
        annotations = history.undo()
        pruneSelection()
    }

    /// Re-apply the last undone mutation.
    mutating func redo() {
        guard history.canRedo else { return }
        annotations = history.redo()
        pruneSelection()
    }

    // MARK: - Private

    private enum Drag {
        case creating(id: Annotation.ID, origin: CGPoint)
        case moving(id: Annotation.ID, start: CGPoint, original: CGRect)
        case resizing(id: Annotation.ID, handle: ResizeHandle, original: CGRect)
    }

    private mutating func setShape(_ id: Annotation.ID, _ shape: Annotation.Shape) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        annotations[index].shape = shape
    }

    private mutating func commit() {
        history.push(annotations)
    }

    private mutating func pruneSelection() {
        if let selection, !annotations.contains(where: { $0.id == selection }) {
            self.selection = nil
        }
    }

    private static func standardRect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y),
               width: abs(b.x - a.x), height: abs(b.y - a.y))
    }
}
