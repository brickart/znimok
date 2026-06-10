import XCTest
import CoreGraphics

/// Unit tests for the `EditorState` reducer (ADR 0007): Rectangle create/move/resize via image-space
/// pointer gestures, topmost selection in Stacking Order, Tool Persistence, Delete, and undo/redo
/// across every mutation. No window — the whole engine runs as pure values.
final class EditorStateTests: XCTestCase {

    // MARK: - Create (Rectangle tool)

    func testRectangleToolCreatesByDrag() {
        var editor = EditorState()
        editor.selectTool(.rectangle)

        drawRectangle(&editor, from: CGPoint(x: 10, y: 20), to: CGPoint(x: 110, y: 80))

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(editor.selectedAnnotation?.shape.boundingRect,
                       CGRect(x: 10, y: 20, width: 100, height: 60))
    }

    func testCreatingAnAnnotationKeepsTheRectangleToolActive() {
        var editor = EditorState()
        editor.selectTool(.rectangle)

        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        // Tool Persistence: the tool stays selected so the user can draw another box immediately.
        XCTAssertEqual(editor.tool, .rectangle)
    }

    func testASubThresholdClickCreatesNoAnnotation() {
        var editor = EditorState()
        editor.selectTool(.rectangle)

        editor.pointerDown(at: CGPoint(x: 5, y: 5))
        editor.pointerUp(at: CGPoint(x: 6, y: 6))

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertNil(editor.selectedAnnotation)
        XCTAssertFalse(editor.canUndo)
    }

    func testNewRectangleIsAppendedOnTopInStackingOrder() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))
        let first = editor.annotations[0].id

        drawRectangle(&editor, from: CGPoint(x: 20, y: 20), to: CGPoint(x: 80, y: 80))

        XCTAssertEqual(editor.annotations.count, 2)
        XCTAssertEqual(editor.annotations.first?.id, first)            // older stays at the back
        XCTAssertEqual(editor.annotations.last?.id, editor.selection)  // newest on top & selected
    }

    // MARK: - Select / Move

    func testSelectToolSelectsTheTopmostAnnotationUnderTheCursor() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))
        drawRectangle(&editor, from: CGPoint(x: 50, y: 50), to: CGPoint(x: 150, y: 150))
        let topId = editor.annotations.last!.id

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 75, y: 75)) // overlap region
        editor.pointerUp(at: CGPoint(x: 75, y: 75))

        XCTAssertEqual(editor.selection, topId)
    }

    func testClickingEmptyCanvasClearsTheSelection() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 300, y: 300))
        editor.pointerUp(at: CGPoint(x: 300, y: 300))

        XCTAssertNil(editor.selection)
    }

    func testDraggingTheBodyMovesTheSelectedAnnotation() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 100))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerDrag(to: CGPoint(x: 70, y: 90))
        editor.pointerUp(at: CGPoint(x: 70, y: 90))

        XCTAssertEqual(editor.selectedAnnotation?.shape.boundingRect,
                       CGRect(x: 20, y: 40, width: 100, height: 100))
    }

    // MARK: - Resize

    func testDraggingACornerHandleResizesTheSelection() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        // Grab the bottom-right handle (corner of the just-created, selected rectangle) and drag out.
        editor.pointerDown(at: CGPoint(x: 100, y: 100), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 160, y: 140))
        editor.pointerUp(at: CGPoint(x: 160, y: 140))

        XCTAssertEqual(editor.selectedAnnotation?.shape.boundingRect,
                       CGRect(x: 0, y: 0, width: 160, height: 140))
    }

    // MARK: - Delete

    func testDeleteRemovesTheSelectedAnnotation() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.deleteSelection()

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertNil(editor.selection)
    }

    func testDeleteWithNoSelectionIsANoOp() {
        var editor = EditorState()

        editor.deleteSelection()

        XCTAssertFalse(editor.canUndo)
    }

    // MARK: - Undo / redo across every mutation

    func testUndoReversesACreate() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.undo()

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertTrue(editor.canRedo)
    }

    func testRedoReappliesACreate() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))
        editor.undo()

        editor.redo()

        XCTAssertEqual(editor.annotations.count, 1)
    }

    func testUndoReversesAMove() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerDrag(to: CGPoint(x: 90, y: 90))
        editor.pointerUp(at: CGPoint(x: 90, y: 90))
        editor.undo()

        XCTAssertEqual(editor.annotations.first?.shape.boundingRect,
                       CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    func testUndoReversesAResize() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.pointerDown(at: CGPoint(x: 100, y: 100), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 200, y: 200))
        editor.pointerUp(at: CGPoint(x: 200, y: 200))
        editor.undo()

        XCTAssertEqual(editor.annotations.first?.shape.boundingRect,
                       CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    func testUndoReversesADelete() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))
        editor.deleteSelection()

        editor.undo()

        XCTAssertEqual(editor.annotations.count, 1)
    }

    func testAPlainClickDoesNotStackHistory() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        // Select the box without moving it — selection changes but nothing undoable happens.
        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerUp(at: CGPoint(x: 50, y: 50))

        editor.undo() // undoes the create, not a phantom move
        XCTAssertTrue(editor.annotations.isEmpty)
    }

    // MARK: - Helpers

    private func drawRectangle(_ editor: inout EditorState, from start: CGPoint, to end: CGPoint) {
        editor.pointerDown(at: start)
        editor.pointerDrag(to: end)
        editor.pointerUp(at: end)
    }
}
