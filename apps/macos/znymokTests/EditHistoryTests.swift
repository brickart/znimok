import XCTest
import CoreGraphics
@testable import Znymok

// MARK: - EditHistory struct unit tests

final class EditHistoryStructTests: XCTestCase {

    var history: EditHistory!

    override func setUp() {
        super.setUp()
        history = EditHistory()
    }

    func test_newHistory_cannotUndo() {
        XCTAssertFalse(history.canUndo)
    }

    func test_newHistory_cannotRedo() {
        XCTAssertFalse(history.canRedo)
    }

    func test_newHistory_undoDepth_isZero() {
        XCTAssertEqual(history.undoDepth, 0)
    }

    func test_newHistory_redoDepth_isZero() {
        XCTAssertEqual(history.redoDepth, 0)
    }

    func test_push_enablesUndo() {
        history.push([])
        XCTAssertTrue(history.canUndo)
    }

    func test_push_clearsRedoStack() {
        history.push([])
        _ = history.undo(current: [])
        XCTAssertTrue(history.canRedo)
        history.push([])
        XCTAssertFalse(history.canRedo, "push must clear the redo stack")
    }

    func test_push_incrementsUndoDepth() {
        history.push([])
        history.push([])
        XCTAssertEqual(history.undoDepth, 2)
    }

    func test_undo_returnsNilWhenStackEmpty() {
        XCTAssertNil(history.undo(current: []))
    }

    func test_undo_returnsPreviousState() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 10, height: 10)))
        history.push([a])
        let restored = history.undo(current: [])
        XCTAssertEqual(restored?.count, 1)
        XCTAssertEqual(restored?.first?.id, a.id)
    }

    func test_undo_enablesRedo() {
        history.push([])
        _ = history.undo(current: [])
        XCTAssertTrue(history.canRedo)
    }

    func test_undo_decrementsUndoDepth() {
        history.push([])
        history.push([])
        _ = history.undo(current: [])
        XCTAssertEqual(history.undoDepth, 1)
    }

    func test_undo_incrementsRedoDepth() {
        history.push([])
        _ = history.undo(current: [])
        XCTAssertEqual(history.redoDepth, 1)
    }

    func test_redo_returnsNilWhenStackEmpty() {
        XCTAssertNil(history.redo(current: []))
    }

    func test_redo_returnsNextState() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 10, height: 10)))
        history.push([])
        _ = history.undo(current: [a])
        let redone = history.redo(current: [])
        XCTAssertEqual(redone?.count, 1)
        XCTAssertEqual(redone?.first?.id, a.id)
    }

    func test_redo_enablesUndo() {
        history.push([])
        _ = history.undo(current: [])
        _ = history.redo(current: [])
        XCTAssertTrue(history.canUndo)
    }

    func test_multipleUndos_restoreCorrectStates() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        let b = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        history.push([])       // state before a
        history.push([a])      // state before b
        let restored1 = history.undo(current: [a, b])
        XCTAssertEqual(restored1?.count, 1)
        XCTAssertEqual(restored1?.first?.id, a.id)
        let restored2 = history.undo(current: [a])
        XCTAssertTrue(restored2?.isEmpty == true)
    }
}

// MARK: - AnnotationCanvas undo/redo integration tests

final class EditHistoryCanvasTests: XCTestCase {

    var canvas: AnnotationCanvas!

    override func setUp() {
        super.setUp()
        canvas = AnnotationCanvas()
    }

    // MARK: - Initial state

    func test_newCanvas_cannotUndo() {
        XCTAssertFalse(canvas.canUndo)
    }

    func test_newCanvas_cannotRedo() {
        XCTAssertFalse(canvas.canRedo)
    }

    // MARK: - Undo / Redo annotation creation

    func test_undo_afterAdd_removesAnnotation() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.undo()
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_undo_afterAdd_returnsTrueWhenSuccessful() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        XCTAssertTrue(canvas.undo())
    }

    func test_undo_whenNothingToUndo_returnsFalse() {
        XCTAssertFalse(canvas.undo())
    }

    func test_undo_clearsSelection() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        XCTAssertNotNil(canvas.selectedID)
        canvas.undo()
        XCTAssertNil(canvas.selectedID)
    }

    func test_redo_afterUndo_restoresAnnotation() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.undo()
        canvas.redo()
        XCTAssertEqual(canvas.annotations.count, 1)
        XCTAssertEqual(canvas.annotations[0].id, a.id)
    }

    func test_redo_whenNothingToRedo_returnsFalse() {
        XCTAssertFalse(canvas.redo())
    }

    func test_redo_clearedByNewAdd() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.undo()
        XCTAssertTrue(canvas.canRedo)
        let b = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(b)
        XCTAssertFalse(canvas.canRedo, "redo stack must be cleared when a new annotation is added")
    }

    func test_undoDepth_reflectsStackSize() {
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        XCTAssertEqual(canvas.historyUndoDepth, 2)
    }

    func test_redoDepth_reflectsStackSize() {
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        canvas.undo()
        canvas.undo()
        XCTAssertEqual(canvas.historyRedoDepth, 2)
    }

    // MARK: - Undo / Redo deletion

    func test_undo_afterDelete_restoresAnnotation() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.deleteSelected()
        canvas.undo()
        XCTAssertEqual(canvas.annotations.count, 1)
        XCTAssertEqual(canvas.annotations[0].id, a.id)
    }

    func test_redo_afterUndoDelete_removesAnnotationAgain() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.deleteSelected()
        canvas.undo()
        canvas.redo()
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_deleteSelected_noHistory_whenNothingSelected() {
        let depthBefore = canvas.historyUndoDepth
        canvas.deleteSelected()
        XCTAssertEqual(canvas.historyUndoDepth, depthBefore, "deleteSelected with no selection must not push history")
    }

    // MARK: - Undo / Redo movement

    func test_undo_afterBeginMoveAndMove_restoresPosition() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.beginMove()
        canvas.moveSelected(by: CGVector(dx: 30, dy: 20))
        canvas.undo()
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
    }

    func test_redo_afterUndoMove_restoresMovedPosition() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.beginMove()
        canvas.moveSelected(by: CGVector(dx: 30, dy: 20))
        canvas.undo()
        canvas.redo()
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 30, y: 20, width: 100, height: 50)))
    }

    func test_beginMove_withNoSelection_doesNotPushHistory() {
        let depthBefore = canvas.historyUndoDepth
        canvas.beginMove()
        XCTAssertEqual(canvas.historyUndoDepth, depthBefore)
    }

    func test_beginMove_withSelection_pushesHistory() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        let depthAfterAdd = canvas.historyUndoDepth
        canvas.beginMove()
        XCTAssertEqual(canvas.historyUndoDepth, depthAfterAdd + 1)
    }

    // MARK: - Undo / Redo resize

    func test_undo_afterBeginResize_noMutation_restoresSameState() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.beginResize()
        canvas.undo()
        XCTAssertEqual(canvas.annotations.count, 1)
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
    }

    func test_beginResize_withNoSelection_doesNotPushHistory() {
        let depthBefore = canvas.historyUndoDepth
        canvas.beginResize()
        XCTAssertEqual(canvas.historyUndoDepth, depthBefore)
    }

    // MARK: - Undo / Redo style changes

    func test_undo_afterApplyStyle_restoresPreviousStyle() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.color = .blue
        canvas.applyStyle(newStyle)
        canvas.undo()
        XCTAssertEqual(canvas.annotations[0].style.color, .orangeRed)
    }

    func test_redo_afterUndoStyleChange_reappliesStyle() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.color = .blue
        canvas.applyStyle(newStyle)
        canvas.undo()
        canvas.redo()
        XCTAssertEqual(canvas.annotations[0].style.color, .blue)
    }

    func test_applyStyle_withNoSelection_doesNotPushHistory() {
        canvas.setActiveTool(.arrow)
        let depthBefore = canvas.historyUndoDepth
        var s = AnnotationStyle.default
        s.color = .green
        canvas.applyStyle(s)
        XCTAssertEqual(canvas.historyUndoDepth, depthBefore, "applyStyle without selection must not push history")
    }

    func test_undo_afterRedactionStyleChange_restoresPreviousMode() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 80, height: 60)))
        canvas.add(a)
        var s = AnnotationStyle.default
        s.redactionMode = .blur
        canvas.applyStyle(s)
        canvas.undo()
        XCTAssertEqual(canvas.annotations[0].style.redactionMode, .pixelate)
    }

    // MARK: - Undo / Redo text edits

    func test_undo_afterBeginEditing_restoresPreEditState() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hello"))
        canvas.add(a)
        canvas.endEditing()
        canvas.beginEditing(id: a.id)
        canvas.updateText("Goodbye")
        canvas.undo()
        if case .text(_, let content) = canvas.annotations[0].geometry {
            XCTAssertEqual(content, "Hello", "Undo after beginEditing must restore pre-edit text")
        } else {
            XCTFail("Expected text geometry")
        }
    }

    func test_redo_afterUndoTextEdit_reappliesText() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hello"))
        canvas.add(a)
        canvas.endEditing()
        canvas.beginEditing(id: a.id)
        canvas.updateText("Goodbye")
        canvas.undo()
        canvas.redo()
        if case .text(_, let content) = canvas.annotations[0].geometry {
            XCTAssertEqual(content, "Goodbye")
        } else {
            XCTFail("Expected text geometry")
        }
    }

    // MARK: - Undo stack for multiple operations

    func test_multipleUndos_restoreCorrectSequence() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 50, height: 50)))
        let b = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 100, y: 100)))
        canvas.add(a)
        canvas.add(b)
        // Undo second add
        canvas.undo()
        XCTAssertEqual(canvas.annotations.count, 1)
        XCTAssertEqual(canvas.annotations[0].id, a.id)
        // Undo first add
        canvas.undo()
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_undoRedoSequence_survivesMultipleRoundTrips() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.undo()
        canvas.redo()
        canvas.undo()
        canvas.redo()
        XCTAssertEqual(canvas.annotations.count, 1)
    }

    // MARK: - Undo clears editing state

    func test_undo_clearsEditingState() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        XCTAssertTrue(canvas.isEditing)
        canvas.undo()
        XCTAssertFalse(canvas.isEditing)
    }

    // MARK: - Keyboard shortcut routing (canvas-level)

    func test_canUndo_isTrueAfterAdd() {
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        XCTAssertTrue(canvas.canUndo)
    }

    func test_canRedo_isTrueAfterUndoingAdd() {
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        canvas.undo()
        XCTAssertTrue(canvas.canRedo)
    }

    func test_canUndo_isFalseOnFreshCanvas() {
        XCTAssertFalse(canvas.canUndo)
    }

    func test_canRedo_isFalseOnFreshCanvas() {
        XCTAssertFalse(canvas.canRedo)
    }

    func test_canRedo_isFalseAfterNewMutation() {
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        canvas.undo()
        XCTAssertTrue(canvas.canRedo)
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        XCTAssertFalse(canvas.canRedo)
    }
}
