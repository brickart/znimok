/// Undo/redo over editor snapshots — the engine behind the header's Undo/Redo buttons and
/// Cmd+Z / Cmd+Shift+Z (CONTEXT.md "Edit History"). A snapshot is whatever `State` the editor wants
/// reversible; the reducer pushes the annotation collection after each committed mutation (create,
/// move, resize, delete).
///
/// Generic and view-free so it unit-tests without launching the app. It holds a `current` state plus
/// a past stack and a future stack; `push` records a new present and clears the redo future, exactly
/// like a standard linear history.
struct EditHistory<State> {
    private var past: [State] = []
    private(set) var current: State
    private var future: [State] = []

    init(_ initial: State) {
        current = initial
    }

    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }

    /// Record a new present state. The prior present moves onto the undo stack and any redo future is
    /// discarded — a fresh edit after undoing forks the timeline.
    mutating func push(_ state: State) {
        past.append(current)
        current = state
        future.removeAll()
    }

    /// Step back to the previous snapshot, if any, and return it. The undone state becomes redoable.
    @discardableResult
    mutating func undo() -> State {
        guard let previous = past.popLast() else { return current }
        future.append(current)
        current = previous
        return current
    }

    /// Step forward to the next snapshot, if any, and return it.
    @discardableResult
    mutating func redo() -> State {
        guard let next = future.popLast() else { return current }
        past.append(current)
        current = next
        return current
    }
}
