import Foundation

/// Snapshot-based undo/redo stack for the annotation list.
///
/// Each mutation on AnnotationCanvas calls push() with the pre-mutation snapshot.
/// Text edits are coalesced: push() is called when editing begins, not on every keystroke.
struct EditHistory {
    private var undoStack: [[Annotation]] = []
    private var redoStack: [[Annotation]] = []

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var undoDepth: Int { undoStack.count }
    var redoDepth: Int { redoStack.count }

    /// Records the current state before a mutation. Clears the redo stack.
    mutating func push(_ state: [Annotation]) {
        undoStack.append(state)
        redoStack.removeAll()
    }

    /// Restores the previous state, pushing the current state onto the redo stack.
    /// Returns the state to restore, or nil if nothing to undo.
    mutating func undo(current: [Annotation]) -> [Annotation]? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(current)
        return previous
    }

    /// Reapplies a previously undone state, pushing the current state onto the undo stack.
    /// Returns the state to restore, or nil if nothing to redo.
    mutating func redo(current: [Annotation]) -> [Annotation]? {
        guard let next = redoStack.popLast() else { return nil }
        undoStack.append(current)
        return next
    }
}
