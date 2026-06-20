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

    // MARK: - Stroke width (one control shared by Arrow and Rectangle)

    func testPickingAWidthWithAToolActiveStylesNewAnnotations() {
        var editor = EditorState()
        editor.selectTool(.arrow)

        editor.setStrokeWidth(8)
        drawArrow(&editor, from: .zero, to: CGPoint(x: 60, y: 0))

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeWidth, 8)
    }

    func testPickingAWidthWithAToolActiveIsNotAnUndoableEdit() {
        var editor = EditorState()
        editor.selectTool(.rectangle)

        editor.setStrokeWidth(2)

        XCTAssertFalse(editor.canUndo)
    }

    func testChangingASelectedObjectsWidthUpdatesItAndItsToolsDefault() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.selectTool(.select)
        click(&editor, at: CGPoint(x: 25, y: 25))

        editor.setStrokeWidth(12)

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeWidth, 12)
        XCTAssertEqual(editor.styleDefaults.style(for: .rectangle).strokeWidth, 12)
    }

    func testWidthEditOnASelectionIsUndoableButNeverRewindsTheDefault() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.setStrokeWidth(12) // the just-drawn rectangle is still selected

        editor.undo()

        XCTAssertEqual(editor.annotations.first?.style.strokeWidth,
                       Annotation.Style.default.strokeWidth)
        XCTAssertEqual(editor.styleDefaults.style(for: .rectangle).strokeWidth, 12)
    }

    func testArrowAndRectangleKeepTheirOwnWidthDefaults() {
        // The control is shared (same discrete steps), the session default is not — each tool
        // keeps its own (CONTEXT.md "Session Style Defaults").
        var editor = EditorState()
        editor.selectTool(.arrow)
        editor.setStrokeWidth(1)

        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeWidth,
                       Annotation.Style.default.strokeWidth)
    }

    func testRepickingTheSameWidthOnASelectionDoesNotStackHistory() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.setStrokeWidth(8)
        editor.setStrokeWidth(8)
        editor.undo()

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeWidth,
                       Annotation.Style.default.strokeWidth)
    }

    // MARK: - Text size (S/M/L)

    func testPickingATextSizeWithTheTextToolStylesNewLabels() {
        var editor = EditorState()
        editor.selectTool(.text)
        editor.setFontSize(44)

        editor.pointerDown(at: CGPoint(x: 10, y: 10)) // Text places by click and starts editing

        XCTAssertEqual(editor.selectedAnnotation?.style.fontSize, 44)
    }

    func testResizingASelectedLabelUpdatesItAndTheTextToolsDefault() {
        var editor = EditorState()
        editor.selectTool(.text)
        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.updateEditingText("Hello", box: CGRect(x: 10, y: 10, width: 80, height: 40))
        editor.commitTextEditing() // committed label stays selected

        editor.setFontSize(22)

        XCTAssertEqual(editor.selectedAnnotation?.style.fontSize, 22)
        XCTAssertEqual(editor.styleDefaults.style(for: .text).fontSize, 22)
    }

    func testTextSizeEditOnASelectionIsUndoableButNeverRewindsTheDefault() {
        var editor = EditorState()
        editor.selectTool(.text)
        editor.pointerDown(at: CGPoint(x: 10, y: 10))
        editor.updateEditingText("Hello", box: CGRect(x: 10, y: 10, width: 80, height: 40))
        editor.commitTextEditing()
        editor.setFontSize(22)

        editor.undo()

        XCTAssertEqual(editor.annotations.first?.style.fontSize,
                       Annotation.Style.default.fontSize)
        XCTAssertEqual(editor.styleDefaults.style(for: .text).fontSize, 22)
    }

    // MARK: - Rectangle Fill (None plus swatches)

    func testPickingAFillWithTheRectangleToolStylesNewRectangles() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        editor.setFillColor(green)

        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.fillColor, green)
    }

    func testFillingASelectedRectangleUpdatesItAndTheToolsDefault() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.setFillColor(blue)

        XCTAssertEqual(editor.selectedAnnotation?.style.fillColor, blue)
        XCTAssertEqual(editor.styleDefaults.style(for: .rectangle).fillColor, blue)
    }

    func testFillBackToNoneIsAnUndoableEditAndBecomesTheDefault() {
        // None is a real choice, not an absence: picking it restyles the object (undoable) and the
        // Rectangle tool's next boxes are unfilled again.
        var editor = EditorState()
        editor.selectTool(.rectangle)
        editor.setFillColor(blue)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.setFillColor(nil)

        XCTAssertNil(editor.selectedAnnotation?.style.fillColor)
        XCTAssertNil(editor.styleDefaults.style(for: .rectangle).fillColor)
        editor.undo()
        XCTAssertEqual(editor.annotations.first?.style.fillColor, blue)
        XCTAssertNil(editor.styleDefaults.style(for: .rectangle).fillColor)
    }

    func testRepickingTheSameFillOnASelectionDoesNotStackHistory() {
        var editor = EditorState()
        editor.selectTool(.rectangle)
        drawRectangle(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.setFillColor(green)
        editor.setFillColor(green)
        editor.undo()

        XCTAssertNil(editor.selectedAnnotation?.style.fillColor)
    }

    // MARK: - Redaction mode & strength

    func testPickingBlurModeWithTheRedactionToolStylesNewRedactions() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        editor.setRedactionMode(.blur)

        drawRedaction(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.redactionMode, .blur)
    }

    func testPickingAStrengthWithTheRedactionToolStylesNewRedactions() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        editor.setRedactionStrength(.light)

        drawRedaction(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.redactionStrength, .light)
    }

    func testChangingASelectedRedactionsModeUpdatesItAndTheToolsDefault() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        drawRedaction(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.setRedactionMode(.blur)

        XCTAssertEqual(editor.selectedAnnotation?.style.redactionMode, .blur)
        XCTAssertEqual(editor.styleDefaults.style(for: .redaction).redactionMode, .blur)
    }

    func testModeAndStrengthEditsAreUndoableButNeverRewindTheDefaults() {
        var editor = EditorState()
        editor.selectTool(.redaction)
        drawRedaction(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        editor.setRedactionMode(.blur)
        editor.setRedactionStrength(.light)

        editor.undo() // reverts the strength edit
        editor.undo() // reverts the mode edit

        XCTAssertEqual(editor.annotations.first?.style.redactionMode, .pixelate)
        XCTAssertEqual(editor.annotations.first?.style.redactionStrength, .strong)
        XCTAssertEqual(editor.styleDefaults.style(for: .redaction).redactionMode, .blur)
        XCTAssertEqual(editor.styleDefaults.style(for: .redaction).redactionStrength, .light)
    }

    // MARK: - Line & Ellipse defaults and last-used-wins (Layer 5 Slice 1)

    func testLineAndEllipseDefaultToTheOrangeRedDefaultAnnotationStyle() {
        var editor = EditorState()

        editor.selectTool(.line)
        drawLine(&editor, from: .zero, to: CGPoint(x: 60, y: 0))
        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, .defaultAnnotation)

        editor.selectTool(.ellipse)
        drawEllipse(&editor, from: .zero, to: CGPoint(x: 50, y: 50))
        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, .defaultAnnotation)
    }

    func testTheStrokeWidthControlIsSharedAcrossArrowRectangleLineAndEllipse() {
        // One control, the same discrete steps — picking it with each tool active styles that tool's
        // new annotation. (The session default stays per-tool; that's covered separately.)
        for tool in [EditorState.Tool.arrow, .rectangle, .line, .ellipse] {
            var editor = EditorState()
            editor.selectTool(tool)
            editor.setStrokeWidth(8)
            drawShape(&editor, from: .zero, to: CGPoint(x: 60, y: 60))

            XCTAssertEqual(editor.selectedAnnotation?.style.strokeWidth, 8,
                           "stroke-width control should style a new \(tool)")
        }
    }

    func testPickingALineColorWithTheToolActiveStylesNewLines() {
        var editor = EditorState()
        editor.selectTool(.line)

        editor.setStrokeColor(blue)
        drawLine(&editor, from: .zero, to: CGPoint(x: 60, y: 0))

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, blue)
    }

    func testRecoloringASelectedLineUpdatesTheLineToolsSessionDefault() {
        var editor = EditorState()
        editor.selectTool(.line)
        drawLine(&editor, from: .zero, to: CGPoint(x: 60, y: 0))
        editor.selectTool(.select)
        click(&editor, at: CGPoint(x: 30, y: 0))

        editor.setStrokeColor(green)

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, green)
        XCTAssertEqual(editor.styleDefaults.style(for: .line).strokeColor, green)
    }

    func testPickingAFillWithTheEllipseToolStylesNewEllipses() {
        var editor = EditorState()
        editor.selectTool(.ellipse)
        editor.setFillColor(green)

        drawEllipse(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.fillColor, green)
    }

    func testFillingASelectedEllipseUpdatesItAndTheEllipseToolsDefault() {
        var editor = EditorState()
        editor.selectTool(.ellipse)
        drawEllipse(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        editor.setFillColor(blue)

        XCTAssertEqual(editor.selectedAnnotation?.style.fillColor, blue)
        XCTAssertEqual(editor.styleDefaults.style(for: .ellipse).fillColor, blue)
    }

    func testLineAndEllipseKeepTheirOwnColorDefaults() {
        var editor = EditorState()
        editor.selectTool(.line)
        editor.setStrokeColor(blue)

        editor.selectTool(.ellipse)
        drawEllipse(&editor, from: .zero, to: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.strokeColor, .defaultAnnotation)
    }

    func testContextualToolReflectsLineAndEllipse() {
        var editor = EditorState()
        editor.selectTool(.line)
        XCTAssertEqual(editor.contextualTool, .line)

        editor.selectTool(.ellipse)
        XCTAssertEqual(editor.contextualTool, .ellipse)
    }

    // MARK: - Number Marker defaults & last-used-wins (Layer 5 Slice 2)

    func testNumberBadgesDefaultToOrangeRedFillWhiteDigitMedium() {
        var editor = EditorState()
        editor.selectTool(.number)

        placeNumber(&editor, at: CGPoint(x: 50, y: 50))

        let style = editor.selectedAnnotation!.style
        XCTAssertEqual(style.fillColor, .defaultAnnotation)     // orange-red badge fill
        XCTAssertEqual(style.markerSize, .medium)               // medium size
        // The digit color is derived for contrast — white on the orange-red default.
        XCTAssertEqual(style.fillColor!.contrastingDigit,
                       RGBAColor(red: 1, green: 1, blue: 1, alpha: 1))
    }

    func testPickingABadgeFillWithTheNumberToolStylesNewBadges() {
        var editor = EditorState()
        editor.selectTool(.number)
        editor.setFillColor(blue)

        placeNumber(&editor, at: CGPoint(x: 50, y: 50))

        XCTAssertEqual(editor.selectedAnnotation?.style.fillColor, blue)
    }

    func testChangingABadgeSizeUpdatesItAndTheNumberToolsDefault() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 50, y: 50)) // placed badge stays selected

        editor.setMarkerSize(.large)

        XCTAssertEqual(editor.selectedAnnotation?.style.markerSize, .large)
        XCTAssertEqual(editor.styleDefaults.style(for: .number).markerSize, .large)
    }

    func testBadgeSizeEditOnASelectionIsUndoableButNeverRewindsTheDefault() {
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 50, y: 50))
        editor.setMarkerSize(.small)

        editor.undo() // reverts the size edit; the placed badge's create is the next undo

        XCTAssertEqual(editor.annotations.first?.style.markerSize, .medium)
        XCTAssertEqual(editor.styleDefaults.style(for: .number).markerSize, .small)
    }

    func testNextBadgeAdoptsTheLastUsedSizeAndFill() {
        // Last-used wins per tool: picking a size and fill on a selected badge makes the next badge
        // adopt them.
        var editor = EditorState()
        editor.selectTool(.number)
        placeNumber(&editor, at: CGPoint(x: 50, y: 50))
        editor.setMarkerSize(.large)
        editor.setFillColor(green)

        placeNumber(&editor, at: CGPoint(x: 120, y: 120))

        XCTAssertEqual(editor.selectedAnnotation?.style.markerSize, .large)
        XCTAssertEqual(editor.selectedAnnotation?.style.fillColor, green)
    }

    func testContextualToolReflectsNumber() {
        var editor = EditorState()
        editor.selectTool(.number)
        XCTAssertEqual(editor.contextualTool, .number)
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

    private func drawRedaction(_ editor: inout EditorState, from start: CGPoint, to end: CGPoint) {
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

    /// A create drag with whatever tool is active — used to exercise one behavior across several tools.
    private func drawShape(_ editor: inout EditorState, from start: CGPoint, to end: CGPoint) {
        editor.pointerDown(at: start)
        editor.pointerDrag(to: end)
        editor.pointerUp(at: end)
    }

    private func placeNumber(_ editor: inout EditorState, at point: CGPoint) {
        editor.pointerDown(at: point)
        editor.pointerUp(at: point)
    }

    private func click(_ editor: inout EditorState, at point: CGPoint) {
        editor.pointerDown(at: point)
        editor.pointerUp(at: point)
    }
}
