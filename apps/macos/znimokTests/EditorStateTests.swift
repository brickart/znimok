import XCTest
import CoreGraphics

/// Unit tests for the `EditorState` reducer (ADR 0007): Rectangle create/move/resize via image-space
/// pointer gestures, topmost selection in Stacking Order, tools staying active, Delete, and undo/redo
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

        // The tool stays selected so the user can draw another box immediately.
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

    // MARK: - Arrow tool

    func testArrowToolCreatesByDrag() {
        var editor = EditorState()
        editor.selectTool(.arrow)

        drawArrow(&editor, from: CGPoint(x: 10, y: 20), to: CGPoint(x: 110, y: 80))

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .arrow(start: CGPoint(x: 10, y: 20), end: CGPoint(x: 110, y: 80)))
    }

    func testCreatingAnArrowKeepsTheArrowToolActive() {
        var editor = EditorState()
        editor.selectTool(.arrow)

        drawArrow(&editor, from: .zero, to: CGPoint(x: 60, y: 60))

        XCTAssertEqual(editor.tool, .arrow) // the tool stays active
    }

    func testASubThresholdArrowClickCreatesNoAnnotation() {
        var editor = EditorState()
        editor.selectTool(.arrow)

        editor.pointerDown(at: CGPoint(x: 5, y: 5))
        editor.pointerUp(at: CGPoint(x: 6, y: 6))

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertFalse(editor.canUndo)
    }

    func testDraggingTheBodyMovesTheWholeArrow() {
        var editor = EditorState()
        editor.selectTool(.arrow)
        drawArrow(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 0), handleRadius: 6) // on the shaft
        editor.pointerDrag(to: CGPoint(x: 60, y: 10))
        editor.pointerUp(at: CGPoint(x: 60, y: 10))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .arrow(start: CGPoint(x: 10, y: 10), end: CGPoint(x: 110, y: 10)))
    }

    func testEachArrowEndpointDragsIndependently() {
        var editor = EditorState()
        editor.selectTool(.arrow)
        drawArrow(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        // Grab the end handle of the just-drawn, selected arrow and drag it down — the start stays put.
        editor.pointerDown(at: CGPoint(x: 100, y: 0), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 100, y: 50))
        editor.pointerUp(at: CGPoint(x: 100, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 50)))
    }

    // MARK: - Shift Constraints

    func testShiftConstrainsAnArrowWhileDrawing() throws {
        var editor = EditorState()
        editor.selectTool(.arrow)

        editor.pointerDown(at: CGPoint(x: 0, y: 0))
        editor.pointerDrag(to: CGPoint(x: 100, y: 8), shiftConstrained: true)
        editor.pointerUp(at: CGPoint(x: 100, y: 8), shiftConstrained: true)

        // The shallow drag snaps to horizontal — the head lands level with the tail.
        let end = try XCTUnwrap(arrowEnd(of: editor.selectedAnnotation))
        XCTAssertEqual(end.y, 0, accuracy: 0.0001)
    }

    func testShiftConstrainsAnArrowWhileAdjustingAnEndpoint() throws {
        var editor = EditorState()
        editor.selectTool(.arrow)
        drawArrow(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        // Drag the end down-ish but hold Shift: it snaps to a clean 45° from the fixed start.
        editor.pointerDown(at: CGPoint(x: 100, y: 0), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 100, y: 90), shiftConstrained: true)
        editor.pointerUp(at: CGPoint(x: 100, y: 90), shiftConstrained: true)

        let end = try XCTUnwrap(arrowEnd(of: editor.selectedAnnotation))
        XCTAssertEqual(end.x, end.y, accuracy: 0.0001) // exactly diagonal from (0,0)
    }

    func testShiftConstrainsTheRectangleToolToASquare() {
        var editor = EditorState()
        editor.selectTool(.rectangle)

        editor.pointerDown(at: CGPoint(x: 0, y: 0))
        editor.pointerDrag(to: CGPoint(x: 100, y: 40), shiftConstrained: true)
        editor.pointerUp(at: CGPoint(x: 100, y: 40), shiftConstrained: true)

        XCTAssertEqual(editor.selectedAnnotation?.shape.boundingRect,
                       CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    // MARK: - Undo / redo for the arrow

    func testUndoReversesAnArrowCreate() {
        var editor = EditorState()
        editor.selectTool(.arrow)
        drawArrow(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.undo()

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertTrue(editor.canRedo)
    }

    func testUndoReversesAnArrowMove() {
        var editor = EditorState()
        editor.selectTool(.arrow)
        drawArrow(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 0), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 80, y: 30))
        editor.pointerUp(at: CGPoint(x: 80, y: 30))
        editor.undo()

        XCTAssertEqual(editor.annotations.first?.shape,
                       .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0)))
    }

    func testUndoReversesAnArrowEndpointAdjust() {
        var editor = EditorState()
        editor.selectTool(.arrow)
        drawArrow(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        editor.pointerDown(at: CGPoint(x: 100, y: 0), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 140, y: 60))
        editor.pointerUp(at: CGPoint(x: 140, y: 60))
        editor.undo()

        XCTAssertEqual(editor.annotations.first?.shape,
                       .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0)))
    }

    // MARK: - Text tool

    func testTextToolPlacesABoxAndEntersEditing() {
        var editor = EditorState()
        editor.selectTool(.text)

        editor.pointerDown(at: CGPoint(x: 40, y: 50))

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertTrue(editor.isEditingText)
        XCTAssertEqual(editor.editingText, editor.annotations.first?.id)
        XCTAssertEqual(editor.selection, editor.annotations.first?.id) // placed & selected
        XCTAssertEqual(textString(of: editor.annotations.first), "")    // empty draft
    }

    func testCreatingTextKeepsTheTextToolActive() {
        var editor = EditorState()
        editor.selectTool(.text)

        placeText(&editor, at: CGPoint(x: 10, y: 10), string: "Note")

        XCTAssertEqual(editor.tool, .text) // the tool stays active
        XCTAssertFalse(editor.isEditingText)
    }

    func testCommittingNonEmptyTextStoresItAndIsUndoable() {
        var editor = EditorState()
        editor.selectTool(.text)

        placeText(&editor, at: CGPoint(x: 10, y: 10), string: "Note")

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(textString(of: editor.annotations.first), "Note")
        XCTAssertTrue(editor.canUndo)

        editor.undo()
        XCTAssertTrue(editor.annotations.isEmpty)
    }

    func testAnEmptyTextBoxIsDiscardedOnCommit() {
        var editor = EditorState()
        editor.selectTool(.text)

        placeText(&editor, at: CGPoint(x: 10, y: 10), string: "   ") // whitespace only

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertNil(editor.selection)
        XCTAssertFalse(editor.canUndo) // a discarded draft never touches history
    }

    func testDoubleClickReEditsACommittedTextAndIsUndoable() {
        var editor = EditorState()
        editor.selectTool(.text)
        placeText(&editor, at: CGPoint(x: 10, y: 10), string: "Hi")
        let id = editor.annotations.first!.id

        editor.selectTool(.select)
        editor.beginEditingText(id)
        XCTAssertTrue(editor.isEditingText)
        editor.updateEditingText("Hello", box: CGRect(x: 10, y: 10, width: 60, height: 30))
        editor.commitTextEditing()

        XCTAssertEqual(textString(of: editor.annotations.first), "Hello")
        editor.undo()
        XCTAssertEqual(textString(of: editor.annotations.first), "Hi") // edit reverts to the prior label
    }

    func testReEditingAToEmptyTextDeletesItUndoably() {
        var editor = EditorState()
        editor.selectTool(.text)
        placeText(&editor, at: CGPoint(x: 10, y: 10), string: "Hi")
        let id = editor.annotations.first!.id

        editor.beginEditingText(id)
        editor.updateEditingText("", box: CGRect(x: 10, y: 10, width: 0, height: 30))
        editor.commitTextEditing()

        XCTAssertTrue(editor.annotations.isEmpty) // emptying a committed label deletes it
        editor.undo()
        XCTAssertEqual(editor.annotations.count, 1) // …and the delete is undoable
    }

    func testReEditingWithNoChangeDoesNotStackHistory() {
        var editor = EditorState()
        editor.selectTool(.text)
        let box = CGRect(x: 10, y: 10, width: 40, height: 30)
        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.updateEditingText("Hi", box: box)
        editor.commitTextEditing()
        let id = editor.annotations.first!.id

        editor.beginEditingText(id)
        editor.updateEditingText("Hi", box: box) // unchanged
        editor.commitTextEditing()

        editor.undo() // undoes the create, not a phantom edit
        XCTAssertTrue(editor.annotations.isEmpty)
    }

    func testTextMovesWithTheSelectTool() {
        var editor = EditorState()
        editor.selectTool(.text)
        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.updateEditingText("Hi", box: CGRect(x: 10, y: 10, width: 80, height: 30))
        editor.commitTextEditing()

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 20, y: 20)) // inside the box
        editor.pointerDrag(to: CGPoint(x: 50, y: 40))
        editor.pointerUp(at: CGPoint(x: 50, y: 40))

        XCTAssertEqual(editor.selectedAnnotation?.shape.boundingRect,
                       CGRect(x: 40, y: 30, width: 80, height: 30))
    }

    func testDeletingTextIsUndoable() {
        var editor = EditorState()
        editor.selectTool(.text)
        placeText(&editor, at: CGPoint(x: 10, y: 10), string: "Hi")

        editor.deleteSelection() // the placed label stays selected after commit
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.undo()
        XCTAssertEqual(editor.annotations.count, 1)
    }

    // MARK: - Manual Redaction tool

    func testRedactionToolCreatesByDrag() {
        var editor = EditorState()
        editor.selectTool(.redaction)

        drawRectangle(&editor, from: CGPoint(x: 10, y: 20), to: CGPoint(x: 110, y: 80))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .redaction(CGRect(x: 10, y: 20, width: 100, height: 60)))
    }

    func testCreatingARedactionKeepsTheRedactionToolActive() {
        var editor = EditorState()
        editor.selectTool(.redaction)

        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.tool, .redaction) // the tool stays active
    }

    func testASubThresholdRedactionClickCreatesNoAnnotation() {
        var editor = EditorState()
        editor.selectTool(.redaction)

        editor.pointerDown(at: CGPoint(x: 5, y: 5))
        editor.pointerUp(at: CGPoint(x: 6, y: 6))

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertFalse(editor.canUndo)
    }

    func testRedactionMovesWithTheSelectTool() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerDrag(to: CGPoint(x: 70, y: 90))
        editor.pointerUp(at: CGPoint(x: 70, y: 90))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .redaction(CGRect(x: 20, y: 40, width: 100, height: 100)))
    }

    func testRedactionResizesByItsHandles() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.pointerDown(at: CGPoint(x: 100, y: 100), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 160, y: 140))
        editor.pointerUp(at: CGPoint(x: 160, y: 140))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .redaction(CGRect(x: 0, y: 0, width: 160, height: 140)))
    }

    func testShiftConstrainsTheRedactionToolToASquare() {
        var editor = EditorState()
        editor.selectTool(.redaction)

        editor.pointerDown(at: CGPoint(x: 0, y: 0))
        editor.pointerDrag(to: CGPoint(x: 100, y: 40), shiftConstrained: true)
        editor.pointerUp(at: CGPoint(x: 100, y: 40), shiftConstrained: true)

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .redaction(CGRect(x: 0, y: 0, width: 100, height: 100)))
    }

    func testUndoAndRedoCoverRedactionCreateMoveResizeAndDelete() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 100, y: 100))         // create

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerDrag(to: CGPoint(x: 70, y: 70))
        editor.pointerUp(at: CGPoint(x: 70, y: 70))                              // move

        editor.pointerDown(at: CGPoint(x: 120, y: 120), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 160, y: 160))
        editor.pointerUp(at: CGPoint(x: 160, y: 160))                            // resize

        editor.deleteSelection()                                                 // delete
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.undo() // delete
        XCTAssertEqual(editor.annotations.first?.shape,
                       .redaction(CGRect(x: 20, y: 20, width: 140, height: 140)))
        editor.undo() // resize
        XCTAssertEqual(editor.annotations.first?.shape,
                       .redaction(CGRect(x: 20, y: 20, width: 100, height: 100)))
        editor.undo() // move
        XCTAssertEqual(editor.annotations.first?.shape,
                       .redaction(CGRect(x: 0, y: 0, width: 100, height: 100)))
        editor.undo() // create
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.redo()
        XCTAssertEqual(editor.annotations.first?.shape,
                       .redaction(CGRect(x: 0, y: 0, width: 100, height: 100)))
    }

    func testEscapeCancelsAnInProgressRedactionDraw() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        editor.pointerDown(at: .zero)
        editor.pointerDrag(to: CGPoint(x: 50, y: 50)) // mid-draw, mouse still down

        XCTAssertEqual(editor.escape(), .canceledDraw)
        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertFalse(editor.canUndo)
    }

    func testEscapeClearsARedactionSelectionLikeAnyOtherTool() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        XCTAssertNotNil(editor.selection)

        XCTAssertEqual(editor.escape(), .clearedSelection)
        XCTAssertNil(editor.selection)
        XCTAssertEqual(editor.escape(), .nothingActive) // next Escape closes, matching other tools
    }

    // MARK: - Line tool

    func testLineToolCreatesAHeadlessSegmentByDrag() {
        var editor = EditorState()
        editor.selectTool(.line)

        drawLine(&editor, from: CGPoint(x: 10, y: 20), to: CGPoint(x: 110, y: 80))

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .line(start: CGPoint(x: 10, y: 20), end: CGPoint(x: 110, y: 80)))
    }

    func testCreatingALineKeepsTheLineToolActive() {
        var editor = EditorState()
        editor.selectTool(.line)

        drawLine(&editor, from: .zero, to: CGPoint(x: 60, y: 60))

        XCTAssertEqual(editor.tool, .line) // the tool stays active
    }

    func testASubThresholdLineClickCreatesNoAnnotation() {
        var editor = EditorState()
        editor.selectTool(.line)

        editor.pointerDown(at: CGPoint(x: 5, y: 5))
        editor.pointerUp(at: CGPoint(x: 6, y: 6))

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertFalse(editor.canUndo)
    }

    func testEachLineEndpointDragsIndependently() {
        var editor = EditorState()
        editor.selectTool(.line)
        drawLine(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        // Grab the end handle of the just-drawn, selected line and drag it down — the start stays put.
        editor.pointerDown(at: CGPoint(x: 100, y: 0), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 100, y: 50))
        editor.pointerUp(at: CGPoint(x: 100, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .line(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 50)))
    }

    func testDraggingTheBodyMovesTheWholeLine() {
        var editor = EditorState()
        editor.selectTool(.line)
        drawLine(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 0), handleRadius: 6) // on the segment
        editor.pointerDrag(to: CGPoint(x: 60, y: 10))
        editor.pointerUp(at: CGPoint(x: 60, y: 10))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .line(start: CGPoint(x: 10, y: 10), end: CGPoint(x: 110, y: 10)))
    }

    func testShiftConstrainsALineWhileDrawing() throws {
        var editor = EditorState()
        editor.selectTool(.line)

        editor.pointerDown(at: CGPoint(x: 0, y: 0))
        editor.pointerDrag(to: CGPoint(x: 100, y: 8), shiftConstrained: true)
        editor.pointerUp(at: CGPoint(x: 100, y: 8), shiftConstrained: true)

        // The shallow drag snaps to horizontal — the end lands level with the start.
        let end = try XCTUnwrap(lineEnd(of: editor.selectedAnnotation))
        XCTAssertEqual(end.y, 0, accuracy: 0.0001)
    }

    func testShiftConstrainsALineWhileAdjustingAnEndpoint() throws {
        var editor = EditorState()
        editor.selectTool(.line)
        drawLine(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0))

        editor.pointerDown(at: CGPoint(x: 100, y: 0), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 100, y: 90), shiftConstrained: true)
        editor.pointerUp(at: CGPoint(x: 100, y: 90), shiftConstrained: true)

        let end = try XCTUnwrap(lineEnd(of: editor.selectedAnnotation))
        XCTAssertEqual(end.x, end.y, accuracy: 0.0001) // exactly 45° from (0,0)
    }

    func testUndoAndRedoCoverLineCreateMoveAndEndpointAdjust() {
        var editor = EditorState()
        editor.selectTool(.line)
        drawLine(&editor, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 0)) // create

        editor.pointerDown(at: CGPoint(x: 100, y: 0), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 140, y: 60))
        editor.pointerUp(at: CGPoint(x: 140, y: 60))                            // endpoint adjust

        editor.undo()
        XCTAssertEqual(editor.annotations.first?.shape,
                       .line(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0)))
        editor.undo()
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.redo()
        XCTAssertEqual(editor.annotations.first?.shape,
                       .line(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0)))
    }

    // MARK: - Ellipse tool

    func testEllipseToolCreatesByDrag() {
        var editor = EditorState()
        editor.selectTool(.ellipse)

        drawEllipse(&editor, from: CGPoint(x: 10, y: 20), to: CGPoint(x: 110, y: 80))

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .ellipse(CGRect(x: 10, y: 20, width: 100, height: 60)))
    }

    func testCreatingAnEllipseKeepsTheEllipseToolActive() {
        var editor = EditorState()
        editor.selectTool(.ellipse)

        drawEllipse(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.tool, .ellipse) // the tool stays active
    }

    func testEllipseMovesWithTheSelectTool() {
        var editor = EditorState()
        editor.selectTool(.ellipse)
        drawEllipse(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerDrag(to: CGPoint(x: 70, y: 90))
        editor.pointerUp(at: CGPoint(x: 70, y: 90))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .ellipse(CGRect(x: 20, y: 40, width: 100, height: 100)))
    }

    func testEllipseResizesByItsBoundingBoxHandles() {
        var editor = EditorState()
        editor.selectTool(.ellipse)
        drawEllipse(&editor, from: .zero, to: CGPoint(x: 100, y: 100))

        editor.pointerDown(at: CGPoint(x: 100, y: 100), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 160, y: 140))
        editor.pointerUp(at: CGPoint(x: 160, y: 140))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .ellipse(CGRect(x: 0, y: 0, width: 160, height: 140)))
    }

    func testShiftConstrainsTheEllipseToolToACircle() {
        var editor = EditorState()
        editor.selectTool(.ellipse)

        editor.pointerDown(at: CGPoint(x: 0, y: 0))
        editor.pointerDrag(to: CGPoint(x: 100, y: 40), shiftConstrained: true)
        editor.pointerUp(at: CGPoint(x: 100, y: 40), shiftConstrained: true)

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .ellipse(CGRect(x: 0, y: 0, width: 100, height: 100)))
    }

    func testUndoAndRedoCoverEllipseCreateMoveResizeAndDelete() {
        var editor = EditorState()
        editor.selectTool(.ellipse)
        drawEllipse(&editor, from: .zero, to: CGPoint(x: 100, y: 100))           // create

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerDrag(to: CGPoint(x: 70, y: 70))
        editor.pointerUp(at: CGPoint(x: 70, y: 70))                              // move

        editor.pointerDown(at: CGPoint(x: 120, y: 120), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 160, y: 160))
        editor.pointerUp(at: CGPoint(x: 160, y: 160))                            // resize

        editor.deleteSelection()                                                 // delete
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.undo() // delete
        XCTAssertEqual(editor.annotations.first?.shape,
                       .ellipse(CGRect(x: 20, y: 20, width: 140, height: 140)))
        editor.undo() // resize
        editor.undo() // move
        XCTAssertEqual(editor.annotations.first?.shape,
                       .ellipse(CGRect(x: 0, y: 0, width: 100, height: 100)))
        editor.undo() // create
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.redo()
        XCTAssertEqual(editor.annotations.first?.shape,
                       .ellipse(CGRect(x: 0, y: 0, width: 100, height: 100)))
    }

    // MARK: - Freehand tool (#78)

    func testFreehandToolDrawsAStrokeThroughTheDraggedPoints() {
        var editor = EditorState()
        editor.selectTool(.freehand)

        drawFreehand(&editor, through: [CGPoint(x: 10, y: 10), CGPoint(x: 30, y: 20),
                                        CGPoint(x: 50, y: 15), CGPoint(x: 70, y: 40)])

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .freehand(points: [CGPoint(x: 10, y: 10), CGPoint(x: 30, y: 20),
                                          CGPoint(x: 50, y: 15), CGPoint(x: 70, y: 40)]))
    }

    func testTheStrokeGrowsLiveWhileDragging() {
        var editor = EditorState()
        editor.selectTool(.freehand)

        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.pointerDrag(to: CGPoint(x: 30, y: 10))

        XCTAssertEqual(editor.annotations.first?.shape,
                       .freehand(points: [CGPoint(x: 10, y: 10), CGPoint(x: 30, y: 10)]))
        XCTAssertFalse(editor.canUndo) // nothing is committed until mouse-up
    }

    func testSamplesCloserThanTheMinimumSpacingAreNotStored() {
        var editor = EditorState()
        editor.selectTool(.freehand)

        let jitter = Freehand.minimumSpacing / 4
        drawFreehand(&editor, through: [CGPoint(x: 10, y: 10), CGPoint(x: 10 + jitter, y: 10),
                                        CGPoint(x: 40, y: 10), CGPoint(x: 40, y: 10 + jitter)])

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .freehand(points: [CGPoint(x: 10, y: 10), CGPoint(x: 40, y: 10)]))
    }

    func testCreatingAStrokeKeepsTheFreehandToolActive() {
        var editor = EditorState()
        editor.selectTool(.freehand)

        drawFreehand(&editor, through: [.zero, CGPoint(x: 50, y: 50)])

        XCTAssertEqual(editor.tool, .freehand) // the tool stays active
    }

    func testSelectionChromeIsHiddenOnlyWhileAStrokeIsBeingDrawn() {
        var editor = EditorState()
        editor.selectTool(.freehand)

        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.pointerDrag(to: CGPoint(x: 40, y: 30))
        XCTAssertNotNil(editor.selection)
        XCTAssertFalse(editor.showsSelectionChrome)

        editor.pointerUp(at: CGPoint(x: 40, y: 30))
        XCTAssertTrue(editor.showsSelectionChrome)
    }

    func testAFreehandClickWithoutADragCreatesNoAnnotation() {
        var editor = EditorState()
        editor.selectTool(.freehand)

        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.pointerUp(at: CGPoint(x: 10, y: 10))

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertNil(editor.selection)
        XCTAssertFalse(editor.canUndo)
    }

    func testAFreehandDragWithFewerThanTwoDistinctPointsCreatesNoAnnotation() {
        var editor = EditorState()
        editor.selectTool(.freehand)

        let jitter = Freehand.minimumSpacing / 4
        drawFreehand(&editor, through: [CGPoint(x: 10, y: 10), CGPoint(x: 10 + jitter, y: 10),
                                        CGPoint(x: 10, y: 10 + jitter)])

        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertNil(editor.selection)
        XCTAssertFalse(editor.canUndo)
    }

    func testAFreehandStrokeIsSelectedAlongItsPathWithTheSelectTool() {
        let drawn = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 100)]
        var editor = EditorState()
        editor.selectTool(.freehand)
        drawFreehand(&editor, through: drawn)
        editor.selectTool(.select)

        editor.pointerDown(at: CGPoint(x: 20, y: 80), handleRadius: 6) // inside the box, off the stroke
        editor.pointerUp(at: CGPoint(x: 20, y: 80))
        XCTAssertNil(editor.selection)

        let onStroke = Freehand.smoothed(drawn)[2] // on the curve, off the chord
        editor.pointerDown(at: onStroke, handleRadius: 6)
        editor.pointerUp(at: onStroke)
        XCTAssertNotNil(editor.selection)
    }

    func testDraggingTheBodyMovesEveryPointOfTheStroke() {
        var editor = EditorState()
        editor.selectTool(.freehand)
        drawFreehand(&editor, through: [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0)])

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 30, y: 0))
        editor.pointerDrag(to: CGPoint(x: 40, y: 30))
        editor.pointerUp(at: CGPoint(x: 40, y: 30))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .freehand(points: [CGPoint(x: 10, y: 30), CGPoint(x: 110, y: 30)]))
    }

    func testAFreehandStrokeResizesByItsBoundingBoxScalingEveryPoint() {
        var editor = EditorState()
        editor.selectTool(.freehand)
        drawFreehand(&editor, through: [CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 100),
                                        CGPoint(x: 100, y: 50)])

        editor.pointerDown(at: CGPoint(x: 100, y: 100), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 200, y: 50))
        editor.pointerUp(at: CGPoint(x: 200, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.shape,
                       .freehand(points: [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 50),
                                          CGPoint(x: 200, y: 25)]))
    }

    func testEscapeCancelsAnInProgressFreehandStroke() {
        var editor = EditorState()
        editor.selectTool(.freehand)
        editor.pointerDown(at: .zero)
        editor.pointerDrag(to: CGPoint(x: 40, y: 40))

        XCTAssertEqual(editor.escape(), .canceledDraw)
        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertNil(editor.selection)
        XCTAssertFalse(editor.canUndo)
    }

    func testAFreehandStrokeTakesTheFreehandToolsStyle() {
        var editor = EditorState()
        editor.selectTool(.freehand)
        editor.setStrokeWidth(8)

        drawFreehand(&editor, through: [.zero, CGPoint(x: 50, y: 50)])

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeWidth, 8)
        XCTAssertEqual(editor.contextualTool, .freehand)
    }

    func testUndoAndRedoCoverFreehandCreateMoveResizeAndDelete() {
        let drawn: [CGPoint] = [CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 100), CGPoint(x: 100, y: 50)]
        var editor = EditorState()
        editor.selectTool(.freehand)
        drawFreehand(&editor, through: drawn)                                    // create

        editor.selectTool(.select)
        // On the stroke (rounded to whole pixels, well inside the grab band), away from every handle.
        let onStroke = Freehand.smoothed(drawn)[2]
        let grab = CGPoint(x: onStroke.x.rounded(), y: onStroke.y.rounded())
        let to = CGPoint(x: grab.x + 20, y: grab.y + 20)
        editor.pointerDown(at: grab, handleRadius: 6)
        editor.pointerDrag(to: to)
        editor.pointerUp(at: to)                                                 // move
        let moved = drawn.map { CGPoint(x: $0.x + 20, y: $0.y + 20) }
        XCTAssertEqual(editor.selectedAnnotation?.shape, .freehand(points: moved))

        editor.pointerDown(at: CGPoint(x: 120, y: 120), handleRadius: 6)
        editor.pointerDrag(to: CGPoint(x: 220, y: 120))
        editor.pointerUp(at: CGPoint(x: 220, y: 120))                            // resize
        let resized: Annotation.Shape = .freehand(points: [CGPoint(x: 20, y: 20), CGPoint(x: 120, y: 120),
                                                           CGPoint(x: 220, y: 70)])
        XCTAssertEqual(editor.selectedAnnotation?.shape, resized)

        editor.deleteSelection()                                                 // delete
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.undo() // delete
        XCTAssertEqual(editor.annotations.first?.shape, resized)
        editor.undo() // resize
        XCTAssertEqual(editor.annotations.first?.shape, .freehand(points: moved))
        editor.undo() // move
        XCTAssertEqual(editor.annotations.first?.shape, .freehand(points: drawn))
        editor.undo() // create
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.redo() // create
        XCTAssertEqual(editor.annotations.first?.shape, .freehand(points: drawn))
        editor.redo() // move
        editor.redo() // resize
        XCTAssertEqual(editor.annotations.first?.shape, resized)
    }

    // MARK: - Number marker tool (click-to-place)

    func testNumberToolPlacesABadgeByASingleClick() {
        var editor = EditorState()
        editor.selectTool(.number)

        placeNumber(&editor, at: CGPoint(x: 40, y: 50))

        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(editor.selectedAnnotation?.shape, .number(center: CGPoint(x: 40, y: 50)))
    }

    func testPlacingANumberKeepsTheNumberToolActive() {
        var editor = EditorState()
        editor.selectTool(.number)

        placeNumber(&editor, at: CGPoint(x: 10, y: 10))

        XCTAssertEqual(editor.tool, .number) // the tool stays active
    }

    func testPlacingANumberIsCommittedAndUndoable() {
        var editor = EditorState()
        editor.selectTool(.number)

        placeNumber(&editor, at: CGPoint(x: 10, y: 10))
        XCTAssertTrue(editor.canUndo)

        editor.undo()
        XCTAssertTrue(editor.annotations.isEmpty) // a placed badge is a real object, not a draft
    }

    func testEachClickDropsTheNextNumber() {
        var editor = EditorState()
        editor.selectTool(.number)

        placeNumber(&editor, at: CGPoint(x: 10, y: 10))
        placeNumber(&editor, at: CGPoint(x: 20, y: 20))
        placeNumber(&editor, at: CGPoint(x: 30, y: 30))

        let numbers = Annotation.numberSequence(editor.annotations)
        XCTAssertEqual(editor.annotations.map { numbers[$0.id] }, [1, 2, 3])
    }

    func testANumberBadgeHasNoDragToSizeAndNoHandles() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 50, y: 50))
        let badge = editor.selectedAnnotation!

        // A badge offers no resize/endpoint handle even dead-on its center (it has none).
        XCTAssertNil(AnnotationHitTesting.handle(of: badge, at: CGPoint(x: 50, y: 50), radius: 8))
    }

    func testABadgeIsSelectableInsideItsCircle() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 100, y: 100))
        let id = editor.annotations.first!.id

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 105, y: 100)) // just off-center, inside the medium badge
        editor.pointerUp(at: CGPoint(x: 105, y: 100))

        XCTAssertEqual(editor.selection, id)
    }

    func testMovingABadgePreservesItsNumber() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 10, y: 10))   // 1
        placeNumber(&editor, at: CGPoint(x: 60, y: 60))   // 2
        placeNumber(&editor, at: CGPoint(x: 110, y: 110)) // 3
        let secondId = editor.annotations[1].id

        // Move the middle badge; its position in creation order — and so its number — is unchanged.
        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 60, y: 60))
        editor.pointerDrag(to: CGPoint(x: 200, y: 200))
        editor.pointerUp(at: CGPoint(x: 200, y: 200))

        let numbers = Annotation.numberSequence(editor.annotations)
        XCTAssertEqual(numbers[secondId], 2)
        XCTAssertEqual(editor.annotations.map { numbers[$0.id] }, [1, 2, 3])
    }

    func testDeletingAMiddleBadgeRenumbersTheRest() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 10, y: 10))   // 1
        placeNumber(&editor, at: CGPoint(x: 60, y: 60))   // 2
        placeNumber(&editor, at: CGPoint(x: 110, y: 110)) // 3
        let firstId = editor.annotations[0].id
        let thirdId = editor.annotations[2].id

        // Select and delete the middle badge.
        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 60, y: 60))
        editor.pointerUp(at: CGPoint(x: 60, y: 60))
        editor.deleteSelection()

        // The set reads a clean 1…N with no gap: the former #3 becomes #2.
        let numbers = Annotation.numberSequence(editor.annotations)
        XCTAssertEqual(numbers[firstId], 1)
        XCTAssertEqual(numbers[thirdId], 2)
        XCTAssertEqual(Set(numbers.values), [1, 2])
    }

    func testNextBadgeTakesTheNextNumberAfterADelete() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 10, y: 10))   // 1
        placeNumber(&editor, at: CGPoint(x: 60, y: 60))   // 2

        // Delete #1, then place another — it joins at the end and reads the next clean value.
        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.pointerUp(at: CGPoint(x: 10, y: 10))
        editor.deleteSelection()

        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 110, y: 110))

        let numbers = Annotation.numberSequence(editor.annotations)
        XCTAssertEqual(editor.annotations.map { numbers[$0.id] }, [1, 2]) // no gap, no reused index
    }

    func testNumberToolIgnoresNonBadgesInTheSequence() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50)) // not a badge
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 80, y: 80))
        placeNumber(&editor, at: CGPoint(x: 120, y: 120))

        // Only the two badges are numbered, 1 and 2 — the rectangle never enters the sequence.
        let numbers = Annotation.numberSequence(editor.annotations)
        XCTAssertEqual(numbers.count, 2)
        XCTAssertEqual(Set(numbers.values), [1, 2])
    }

    func testUndoAndRedoCoverBadgePlaceMoveAndDelete() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 50, y: 50))   // place

        editor.selectTool(.select)
        editor.pointerDown(at: CGPoint(x: 50, y: 50))
        editor.pointerDrag(to: CGPoint(x: 90, y: 90))
        editor.pointerUp(at: CGPoint(x: 90, y: 90))       // move
        editor.deleteSelection()                          // delete
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.undo() // delete
        XCTAssertEqual(editor.annotations.first?.shape, .number(center: CGPoint(x: 90, y: 90)))
        editor.undo() // move
        XCTAssertEqual(editor.annotations.first?.shape, .number(center: CGPoint(x: 50, y: 50)))
        editor.undo() // place
        XCTAssertTrue(editor.annotations.isEmpty)

        editor.redo()
        XCTAssertEqual(editor.annotations.first?.shape, .number(center: CGPoint(x: 50, y: 50)))
    }

    // MARK: - Number sequencing (pure helper)

    func testNumberSequenceDerivesOneToNFromCreationOrder() {
        let badges = [badge(at: CGPoint(x: 0, y: 0)),
                      badge(at: CGPoint(x: 10, y: 10)),
                      badge(at: CGPoint(x: 20, y: 20))]

        let numbers = Annotation.numberSequence(badges)

        XCTAssertEqual(badges.map { numbers[$0.id] }, [1, 2, 3])
    }

    func testNumberSequenceIsEmptyWithoutBadges() {
        let rect = Annotation(id: Annotation.ID(),
                              shape: .rectangle(CGRect(x: 0, y: 0, width: 10, height: 10)),
                              style: .default)

        XCTAssertTrue(Annotation.numberSequence([rect]).isEmpty)
    }

    func testNumberSequenceClosesGapsWhenAMiddleBadgeIsRemoved() {
        let first = badge(at: CGPoint(x: 0, y: 0))
        let second = badge(at: CGPoint(x: 10, y: 10))
        let third = badge(at: CGPoint(x: 20, y: 20))

        let numbers = Annotation.numberSequence([first, third]) // `second` removed

        XCTAssertEqual(numbers[first.id], 1)
        XCTAssertEqual(numbers[third.id], 2) // not 3 — the sequence re-derives with no gap
        XCTAssertNil(numbers[second.id])
    }

    // MARK: - Escape Cascade

    func testEscapeClearsANumberSelectionLikeAnyOtherTool() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 50, y: 50))
        XCTAssertNotNil(editor.selection)

        XCTAssertEqual(editor.escape(), .clearedSelection)
        XCTAssertNil(editor.selection)
        XCTAssertEqual(editor.escape(), .nothingActive) // next Escape closes, matching other tools
    }

    func testEscapeCancelsAnInProgressDrawFirst() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        editor.pointerDown(at: CGPoint(x: 0, y: 0))
        editor.pointerDrag(to: CGPoint(x: 50, y: 50)) // mid-draw, mouse still down

        XCTAssertEqual(editor.escape(), .canceledDraw)
        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertNil(editor.selection)
        XCTAssertFalse(editor.canUndo) // a cancelled draw never commits
    }

    func testEscapeCommitsTextEditingBeforeClearingSelection() {
        var editor = EditorState()
        editor.selectTool(.text)
        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.updateEditingText("Hi", box: CGRect(x: 10, y: 10, width: 40, height: 30))

        XCTAssertEqual(editor.escape(), .endedTextEditing)
        XCTAssertFalse(editor.isEditingText)
        XCTAssertEqual(editor.annotations.count, 1)   // committed, not discarded
        XCTAssertNotNil(editor.selection)             // selection survives for the next Escape
    }

    func testEscapeClearsSelectionWhenOnlySomethingIsSelected() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        XCTAssertNotNil(editor.selection)

        XCTAssertEqual(editor.escape(), .clearedSelection)
        XCTAssertNil(editor.selection)
    }

    func testEscapeReportsNothingActiveWhenIdle() {
        var editor = EditorState()

        XCTAssertEqual(editor.escape(), .nothingActive) // the shell closes the editor on this
    }

    func testEscapeWalksTextThenSelectionThenClose() {
        var editor = EditorState()
        editor.selectTool(.text)
        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.updateEditingText("Hi", box: CGRect(x: 10, y: 10, width: 40, height: 30))

        XCTAssertEqual(editor.escape(), .endedTextEditing) // 1: commit the label
        XCTAssertEqual(editor.escape(), .clearedSelection) // 2: drop the selection
        XCTAssertEqual(editor.escape(), .nothingActive)    // 3: nothing left → close
    }

    // MARK: - Crop (Layer 5 Slice 3, ADR 0010)

    func testCropToolOpensTheFrameAtTheFullImage() {
        let editor = croppingEditor()

        XCTAssertEqual(editor.cropFrame, CGRect(x: 0, y: 0, width: 1000, height: 800))
        XCTAssertNil(editor.cropRect) // nothing committed yet
    }

    func testResizingACropHandleAdjustsTheFrame() {
        var editor = croppingEditor()

        // Drag the top-left handle inward; the opposite (bottom-right) corner stays anchored.
        editor.pointerDown(at: CGPoint(x: 0, y: 0), handleRadius: 12)
        editor.pointerDrag(to: CGPoint(x: 100, y: 80))
        editor.pointerUp(at: CGPoint(x: 100, y: 80))

        XCTAssertEqual(editor.cropFrame, CGRect(x: 100, y: 80, width: 900, height: 720))
    }

    func testCropHandleDragClampsToTheFullImageBounds() {
        var editor = croppingEditor()

        // Pulling the top-left handle past the image edge can't grow the frame beyond the image.
        editor.pointerDown(at: CGPoint(x: 0, y: 0), handleRadius: 12)
        editor.pointerDrag(to: CGPoint(x: -200, y: -200))
        editor.pointerUp(at: CGPoint(x: -200, y: -200))

        XCTAssertEqual(editor.cropFrame, CGRect(x: 0, y: 0, width: 1000, height: 800))
    }

    func testDraggingTheCropInteriorMovesTheWholeFrame() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300)) // frame 0,0,400,300

        editor.pointerDown(at: CGPoint(x: 200, y: 150), handleRadius: 12)
        editor.pointerDrag(to: CGPoint(x: 300, y: 250)) // +100,+100
        editor.pointerUp(at: CGPoint(x: 300, y: 250))

        XCTAssertEqual(editor.cropFrame, CGRect(x: 100, y: 100, width: 400, height: 300))
    }

    func testInteriorDragKeepsTheFrameInsideTheImage() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))

        // Shoving the frame far right pins it at the image edge with its size preserved.
        editor.pointerDown(at: CGPoint(x: 200, y: 150), handleRadius: 12)
        editor.pointerDrag(to: CGPoint(x: 2000, y: 150))
        editor.pointerUp(at: CGPoint(x: 2000, y: 150))

        XCTAssertEqual(editor.cropFrame, CGRect(x: 600, y: 0, width: 400, height: 300))
    }

    func testEnterCommitsTheCropAndPushesOneHistoryEntry() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))
        XCTAssertFalse(editor.canUndo)

        editor.commitCrop()

        XCTAssertEqual(editor.cropRect, CGRect(x: 0, y: 0, width: 400, height: 300))
        XCTAssertTrue(editor.canUndo)
    }

    func testASubThresholdFrameCannotBeCommitted() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 4, y: 4)) // below the ~6 px floor

        editor.commitCrop()

        XCTAssertNil(editor.cropRect)      // Enter was a no-op
        XCTAssertFalse(editor.canUndo)
    }

    func testResetReturnsTheFrameToTheFullImage() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))

        editor.resetCrop()

        XCTAssertEqual(editor.cropFrame, CGRect(x: 0, y: 0, width: 1000, height: 800))
    }

    func testEscapeRevertsTheInProgressFrameWithoutHistory() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))

        XCTAssertEqual(editor.escape(), .revertedCrop)
        XCTAssertEqual(editor.cropFrame, CGRect(x: 0, y: 0, width: 1000, height: 800))
        XCTAssertFalse(editor.canUndo) // a reverted frame never reaches Edit History
    }

    func testEscapeOnAnUnchangedFrameFallsThroughToClose() {
        var editor = croppingEditor() // frame == committed (full image), nothing selected

        XCTAssertEqual(editor.escape(), .nothingActive)
    }

    func testSwitchingToolCommitsTheCrop() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))

        editor.selectTool(.select)

        XCTAssertEqual(editor.cropRect, CGRect(x: 0, y: 0, width: 400, height: 300))
        XCTAssertTrue(editor.canUndo)
        XCTAssertNil(editor.cropFrame) // the frame is gone with the Crop tool
    }

    func testUndoAfterACropReExpandsAndRedoReApplies() {
        var editor = croppingEditor()
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))
        editor.commitCrop()

        editor.undo()
        XCTAssertNil(editor.cropRect) // re-expanded to the full image

        editor.redo()
        XCTAssertEqual(editor.cropRect, CGRect(x: 0, y: 0, width: 400, height: 300))
    }

    func testCropAndAnnotationEditsShareOneUndoTimeline() {
        var editor = EditorState(imageSize: CGSize(width: 1000, height: 800))
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: CGPoint(x: 10, y: 10), to: CGPoint(x: 110, y: 110))
        editor.selectTool(.crop)
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))
        editor.commitCrop()

        editor.undo() // undo the crop only
        XCTAssertNil(editor.cropRect)
        XCTAssertEqual(editor.annotations.count, 1)

        editor.undo() // undo the rectangle
        XCTAssertEqual(editor.annotations.count, 0)
    }

    func testCropIsNonDestructiveAndKeepsOffFrameAnnotations() {
        var editor = EditorState(imageSize: CGSize(width: 1000, height: 800))
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: CGPoint(x: 500, y: 400), to: CGPoint(x: 700, y: 600))
        let original = editor.annotations[0].shape

        editor.selectTool(.crop)
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 100, y: 100)) // frame excludes the rectangle
        editor.commitCrop()

        // The annotation keeps its original coordinates and is retained, merely hidden by the frame.
        XCTAssertEqual(editor.annotations.count, 1)
        XCTAssertEqual(editor.annotations[0].shape, original)
    }

    func testContentBoundsAreTheCropRectExceptWhileCropping() {
        var editor = EditorState(imageSize: CGSize(width: 1000, height: 800))
        editor.selectTool(.crop)
        resizeCrop(&editor, bottomRightTo: CGPoint(x: 400, y: 300))
        editor.commitCrop()

        // While the Crop tool is active the full image is the content (so the frame can widen).
        XCTAssertEqual(editor.contentBounds, CGRect(x: 0, y: 0, width: 1000, height: 800))

        editor.selectTool(.select)
        // Every other tool sees only the cropped region.
        XCTAssertEqual(editor.contentBounds, CGRect(x: 0, y: 0, width: 400, height: 300))
    }

    // MARK: - Entering Crop clears the selection (#101)

    func testChoosingCropClearsTheSelection() {
        var editor = editorWithSelectedArrow()
        XCTAssertNotNil(editor.selection)

        editor.selectTool(.crop)

        XCTAssertNil(editor.selection)
        XCTAssertNil(editor.selectedAnnotation)
    }

    func testDeleteWhileCroppingRemovesNothingAndPushesNoHistory() {
        var editor = editorWithSelectedArrow()
        editor.selectTool(.crop)

        editor.deleteSelection()

        XCTAssertEqual(editor.annotations.count, 1) // the arrow is still there
        editor.undo()                              // the only history entry is the arrow's creation
        XCTAssertTrue(editor.annotations.isEmpty)
        XCTAssertFalse(editor.canUndo)
    }

    func testEscapeWhileCroppingAnUntouchedFrameClosesOnTheFirstPress() {
        var editor = editorWithSelectedArrow()
        editor.selectTool(.crop)

        XCTAssertEqual(editor.escape(), .nothingActive) // no hidden selection to clear first
    }

    func testLeavingCropDoesNotRestoreTheEarlierSelection() {
        var editor = editorWithSelectedArrow()
        editor.selectTool(.crop)

        editor.selectTool(.select)

        XCTAssertNil(editor.selection)
    }

    func testSwitchingBetweenNonCropToolsKeepsTheSelection() {
        var editor = editorWithSelectedArrow()
        let arrow = editor.selection
        XCTAssertNotNil(arrow)

        for tool in EditorState.Tool.allCases where tool != .crop {
            editor.selectTool(tool)
            XCTAssertEqual(editor.selection, arrow, "switching to \(tool) dropped the selection")
        }
    }

    func testChoosingCropWhileEditingTextCommitsTheLabel() {
        var editor = EditorState(imageSize: CGSize(width: 1000, height: 800))
        editor.selectTool(.text)
        editor.pointerDown(at: CGPoint(x: 40, y: 50))
        editor.updateEditingText("Note", box: CGRect(x: 40, y: 50, width: 80, height: 30))

        editor.selectTool(.crop) // the header button; the C key is suppressed while typing

        XCTAssertFalse(editor.isEditingText)
        XCTAssertNil(editor.selection)
        XCTAssertEqual(textString(of: editor.annotations.first), "Note") // kept, not discarded
        editor.undo()                                                    // and in Edit History
        XCTAssertTrue(editor.annotations.isEmpty)
    }

    // MARK: - Helpers

    /// A fresh editor over a 1000×800 capture with the Crop tool active (its frame opened at full).
    private func croppingEditor(image: CGSize = CGSize(width: 1000, height: 800)) -> EditorState {
        var editor = EditorState(imageSize: image)
        editor.selectTool(.crop)
        return editor
    }

    /// A fresh editor over a 1000×800 capture with the Arrow tool active and one drawn arrow selected.
    private func editorWithSelectedArrow() -> EditorState {
        var editor = EditorState(imageSize: CGSize(width: 1000, height: 800))
        editor.selectTool(.arrow)
        drawArrow(&editor, from: CGPoint(x: 10, y: 10), to: CGPoint(x: 200, y: 150))
        return editor
    }

    /// Drag the bottom-right Crop handle from the image corner to `point`, shrinking the frame to
    /// `(0, 0, point.x, point.y)`.
    private func resizeCrop(_ editor: inout EditorState, bottomRightTo point: CGPoint) {
        let corner = CGPoint(x: editor.imageSize.width, y: editor.imageSize.height)
        editor.pointerDown(at: corner, handleRadius: 12)
        editor.pointerDrag(to: point)
        editor.pointerUp(at: point)
    }

    private func placeText(_ editor: inout EditorState, at point: CGPoint, string: String,
                           size: CGSize = CGSize(width: 80, height: 30)) {
        editor.pointerDown(at: point)
        editor.updateEditingText(string, box: CGRect(origin: point, size: size))
        editor.commitTextEditing()
    }

    private func textString(of annotation: Annotation?) -> String? {
        guard case let .text(_, string) = annotation?.shape else { return nil }
        return string
    }

    private func drawRectangle(_ editor: inout EditorState, from start: CGPoint, to end: CGPoint) {
        editor.pointerDown(at: start)
        editor.pointerDrag(to: end)
        editor.pointerUp(at: end)
    }

    private func drawArrow(_ editor: inout EditorState, from start: CGPoint, to end: CGPoint) {
        editor.pointerDown(at: start)
        editor.pointerDrag(to: end)
        editor.pointerUp(at: end)
    }

    private func drawLine(_ editor: inout EditorState, from start: CGPoint, to end: CGPoint) {
        editor.pointerDown(at: start)
        editor.pointerDrag(to: end)
        editor.pointerUp(at: end)
    }

    private func drawEllipse(_ editor: inout EditorState, from start: CGPoint, to end: CGPoint) {
        editor.pointerDown(at: start)
        editor.pointerDrag(to: end)
        editor.pointerUp(at: end)
    }

    /// A Freehand drag: press at the first point, drag through the rest, release at the last.
    private func drawFreehand(_ editor: inout EditorState, through points: [CGPoint]) {
        guard let first = points.first, let last = points.last else { return }
        editor.pointerDown(at: first)
        for point in points.dropFirst() { editor.pointerDrag(to: point) }
        editor.pointerUp(at: last)
    }

    /// A single click drops a Number Marker badge (no drag, no editing) — `pointerDown` is the whole
    /// gesture; the `pointerUp` finds no drag and is a no-op.
    private func placeNumber(_ editor: inout EditorState, at point: CGPoint) {
        editor.pointerDown(at: point)
        editor.pointerUp(at: point)
    }

    /// A standalone Number Marker annotation for the pure-sequencing tests.
    private func badge(at center: CGPoint) -> Annotation {
        Annotation(id: Annotation.ID(), shape: .number(center: center), style: .numberDefault)
    }

    private func arrowEnd(of annotation: Annotation?) -> CGPoint? {
        guard case let .arrow(_, end) = annotation?.shape else { return nil }
        return end
    }

    private func lineEnd(of annotation: Annotation?) -> CGPoint? {
        guard case let .line(_, end) = annotation?.shape else { return nil }
        return end
    }
}
