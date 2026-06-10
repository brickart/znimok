import XCTest

/// Unit tests for `EditHistory` (CONTEXT.md "Edit History"): push records a new present and clears
/// the redo future; undo/redo walk the timeline. Tested over plain values — the reducer layers it
/// onto the annotation collection.
final class EditHistoryTests: XCTestCase {

    func testStartsWithNothingToUndoOrRedo() {
        let history = EditHistory<Int>(0)

        XCTAssertFalse(history.canUndo)
        XCTAssertFalse(history.canRedo)
        XCTAssertEqual(history.current, 0)
    }

    func testUndoRestoresThePreviousSnapshot() {
        var history = EditHistory<Int>(0)
        history.push(1)
        history.push(2)

        XCTAssertEqual(history.undo(), 1)
        XCTAssertEqual(history.current, 1)
        XCTAssertTrue(history.canRedo)
    }

    func testRedoReappliesAnUndoneSnapshot() {
        var history = EditHistory<Int>(0)
        history.push(1)
        history.undo()

        XCTAssertEqual(history.redo(), 1)
        XCTAssertEqual(history.current, 1)
        XCTAssertFalse(history.canRedo)
    }

    func testPushAfterUndoForksTheTimelineAndDropsRedo() {
        var history = EditHistory<Int>(0)
        history.push(1)
        history.push(2)
        history.undo() // back to 1, with 2 redoable

        history.push(99) // a fresh edit discards the 2 future

        XCTAssertFalse(history.canRedo)
        XCTAssertEqual(history.current, 99)
        XCTAssertEqual(history.undo(), 1)
    }

    func testUndoAndRedoAreNoOpsAtTheEnds() {
        var history = EditHistory<Int>(7)

        XCTAssertEqual(history.undo(), 7)
        XCTAssertEqual(history.redo(), 7)
        XCTAssertEqual(history.current, 7)
    }
}
