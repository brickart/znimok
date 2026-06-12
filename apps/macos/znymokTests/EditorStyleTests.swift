import XCTest
import CoreGraphics

/// Unit tests for the style engine (Layer 4 Slice 3): **Session Style Defaults** — last-used style
/// wins, one default per tool, session-only — and the reducer's style commands. Same shape as
/// `EditorStateTests`: pure values driven through the public interface, no window.
final class EditorStyleTests: XCTestCase {

    private let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)
    private let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)

    // MARK: - Default Annotation Style

    func testNewAnnotationsStartFromTheDefaultAnnotationStyle() {
        // A fresh EditorState is what an app restart produces, so this is also the "defaults reset
        // to orange-red on restart and are never persisted" guarantee.
        var editor = EditorState()
        editor.selectTool(.rectangle)

        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style, .default)
        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, .defaultAnnotation)
    }

    // MARK: - Picking a color with a tool active

    func testPickingAColorWithAToolActiveStylesNewAnnotations() {
        var editor = EditorState()
        editor.selectTool(.arrow)

        editor.setStrokeColor(blue)
        drawArrow(&editor, from: .zero, to: CGPoint(x: 60, y: 0))

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, blue)
    }

    func testPickingAColorWithAToolActiveIsNotAnUndoableEdit() {
        // Changing a tool default touches no annotation — undo rewinds the canvas, not preferences.
        var editor = EditorState()
        editor.selectTool(.arrow)

        editor.setStrokeColor(blue)

        XCTAssertFalse(editor.canUndo)
    }

    func testEachToolKeepsItsOwnColorDefault() {
        var editor = EditorState()
        editor.selectTool(.arrow)
        editor.setStrokeColor(blue)

        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, .defaultAnnotation)
    }

    func testATextAnnotationAdoptsTheTextToolsSessionDefault() {
        var editor = EditorState()
        editor.selectTool(.text)
        editor.setStrokeColor(green)

        editor.pointerDown(at: CGPoint(x: 10, y: 10)) // Text places by click and starts editing

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, green)
    }

    // MARK: - Picking a color with an object selected (last-used wins)

    func testPickingAColorWithAnObjectSelectedRecolorsThatObject() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.selectTool(.select)
        click(&editor, at: CGPoint(x: 25, y: 25))

        editor.setStrokeColor(blue)

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, blue)
    }

    func testRecoloringASelectedObjectUpdatesThatToolsSessionDefault() {
        // Last-used wins: the pick applied to a selected rectangle is also the Rectangle tool's new
        // session default, even though the Select tool was active when it happened.
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.selectTool(.select)
        click(&editor, at: CGPoint(x: 25, y: 25))
        editor.setStrokeColor(blue)

        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 150, y: 150))

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, blue)
    }

    func testRecoloringASelectionIsUndoableButNeverRewindsTheDefault() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.setStrokeColor(blue) // the just-drawn rectangle is still selected

        editor.undo()

        // The object reverts, the Rectangle tool's session default stays at the last picked color.
        XCTAssertEqual(editor.annotations.first?.style.strokeColor, .defaultAnnotation)
        XCTAssertEqual(editor.styleDefaults.style(for: .rectangle).strokeColor, blue)
    }

    func testRepickingTheSameColorOnASelectionDoesNotStackHistory() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.setStrokeColor(blue)
        editor.setStrokeColor(blue)
        editor.undo()

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, .defaultAnnotation)
    }

    func testColorPickWithSelectActiveAndNothingSelectedIsANoOp() {
        // The slot is empty in this state, so the command has nothing to visibly act on.
        var editor = EditorState()
        editor.selectTool(.select)

        editor.setStrokeColor(blue)

        editor.selectTool(.arrow)
        drawArrow(&editor, from: .zero, to: CGPoint(x: 60, y: 0))
        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, .defaultAnnotation)
    }

    // MARK: - Style model (full Layer 4 modifier matrix)

    func testTheStyleModelCarriesTheFullModifierMatrix() {
        // The model carries every Layer 4 modifier now — color, stroke width, text size, rectangle
        // fill, redaction mode/strength — so Slice 4 adds controls only, never model migrations.
        let style = Annotation.Style.default

        XCTAssertEqual(style.strokeColor, .defaultAnnotation)
        XCTAssertNil(style.fillColor) // Rectangle fill defaults to None
        XCTAssertEqual(style.redactionMode, .pixelate)
        XCTAssertEqual(style.redactionStrength, .strong)
    }

    // MARK: - Contextual style (what the modifier slot shows)

    func testContextualStyleIsTheSelectedObjectsStyle() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.setStrokeColor(blue)

        XCTAssertEqual(editor.contextualStyle?.strokeColor, blue)
    }

    func testContextualStyleIsTheActiveToolsDefaultWhenNothingIsSelected() {
        var editor = EditorState()
        editor.selectTool(.arrow)
        editor.setStrokeColor(green)

        XCTAssertEqual(editor.contextualStyle?.strokeColor, green)
    }

    func testContextualStyleIsNilWithSelectActiveAndNothingSelected() {
        var editor = EditorState()
        editor.selectTool(.select)

        XCTAssertNil(editor.contextualStyle)
    }

    func testContextualToolIsTheSelectedObjectsToolWhateverToolIsActive() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.selectTool(.select)
        click(&editor, at: CGPoint(x: 25, y: 25))

        XCTAssertEqual(editor.contextualTool, .rectangle)
    }

    func testContextualToolIsTheActiveToolWhenNothingIsSelected() {
        var editor = EditorState()
        editor.selectTool(.arrow)

        XCTAssertEqual(editor.contextualTool, .arrow)
    }

    func testContextualToolIsNilWithSelectActiveAndNothingSelected() {
        var editor = EditorState()
        editor.selectTool(.select)

        XCTAssertNil(editor.contextualTool)
    }

    // MARK: - Helpers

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

    private func click(_ editor: inout EditorState, at point: CGPoint) {
        editor.pointerDown(at: point)
        editor.pointerUp(at: point)
    }
}
