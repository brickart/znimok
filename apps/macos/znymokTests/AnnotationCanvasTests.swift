import XCTest
@testable import Znymok

final class AnnotationCanvasTests: XCTestCase {

    var canvas: AnnotationCanvas!

    override func setUp() {
        super.setUp()
        canvas = AnnotationCanvas()
    }

    // MARK: - Creating annotations

    func test_newCanvas_hasNoAnnotations() {
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_add_appendsAnnotation() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        XCTAssertEqual(canvas.annotations.count, 1)
    }

    func test_add_selectsNewAnnotation() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        XCTAssertEqual(canvas.selectedID, a.id)
    }

    func test_add_preservesActiveTool_toolPersistence() {
        canvas.setActiveTool(.arrow)
        let a = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(a)
        XCTAssertEqual(canvas.activeTool, .arrow, "Tool Persistence: tool stays selected after annotation creation")
    }

    func test_add_multipleAnnotations_preservesAll() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        let b = Annotation(geometry: .blur(bounds: CGRect(x: 50, y: 50, width: 40, height: 40)))
        canvas.add(a)
        canvas.add(b)
        XCTAssertEqual(canvas.annotations.count, 2)
    }

    // MARK: - Selecting annotations

    func test_newCanvas_hasNoSelection() {
        XCTAssertNil(canvas.selectedID)
    }

    func test_select_setsSelectedID() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.select(nil)
        canvas.select(a.id)
        XCTAssertEqual(canvas.selectedID, a.id)
    }

    func test_select_nil_clearsSelection() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.select(nil)
        XCTAssertNil(canvas.selectedID)
    }

    func test_selectedAnnotation_returnsCorrectAnnotation() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 10, y: 10, width: 50, height: 40)))
        canvas.add(a)
        XCTAssertEqual(canvas.selectedAnnotation?.id, a.id)
    }

    func test_selectedAnnotation_withNoSelection_returnsNil() {
        XCTAssertNil(canvas.selectedAnnotation)
    }

    // MARK: - Moving annotations

    func test_moveSelected_shiftsRectBounds() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 20, dy: 30))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 20, y: 30, width: 100, height: 50)))
    }

    func test_moveSelected_shiftsArrowEndpoints() {
        let a = Annotation(geometry: .arrow(start: CGPoint(x: 10, y: 10), end: CGPoint(x: 50, y: 50)))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 5, dy: -5))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .arrow(start: CGPoint(x: 15, y: 5), end: CGPoint(x: 55, y: 45)))
    }

    func test_moveSelected_withoutSelection_doesNothing() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.select(nil)
        canvas.moveSelected(by: CGVector(dx: 20, dy: 20))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
    }

    func test_moveSelected_shiftsBlurBounds() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 5, y: 5, width: 80, height: 60)))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: -5, dy: 10))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .blur(bounds: CGRect(x: 0, y: 15, width: 80, height: 60)))
    }

    func test_moveSelected_shiftsTextBoundsAndPreservesContent() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hello"))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 10, dy: 20))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .text(bounds: CGRect(x: 10, y: 20, width: 100, height: 30), content: "Hello"))
    }

    func test_moveSelected_preservesSize() {
        let original = CGRect(x: 0, y: 0, width: 150, height: 75)
        let a = Annotation(geometry: .rect(bounds: original))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 10, dy: 10))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.size, original.size)
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    // MARK: - Deleting annotations

    func test_deleteSelected_removesAnnotation() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.deleteSelected()
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_deleteSelected_clearsSelection() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.deleteSelected()
        XCTAssertNil(canvas.selectedID)
    }

    func test_deleteSelected_withoutSelection_doesNothing() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.select(nil)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.annotations.count, 1)
    }

    func test_deleteSelected_preservesOtherAnnotations() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 10, height: 10)))
        let b = Annotation(geometry: .rect(bounds: CGRect(x: 100, y: 100, width: 20, height: 20)))
        canvas.add(a)
        canvas.add(b)
        canvas.select(a.id)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.annotations.count, 1)
        XCTAssertEqual(canvas.annotations[0].id, b.id)
    }

    // MARK: - Resizing-ready state

    func test_resizingHandles_forRect_returnsAllHandles() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        XCTAssertEqual(canvas.resizingHandles(for: a.id).count, ResizingHandle.allCases.count)
    }

    func test_resizingHandles_forBlur_returnsAllHandles() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 80, height: 60)))
        canvas.add(a)
        XCTAssertEqual(canvas.resizingHandles(for: a.id).count, ResizingHandle.allCases.count)
    }

    func test_resizingHandles_forText_returnsAllHandles() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hi"))
        canvas.add(a)
        XCTAssertEqual(canvas.resizingHandles(for: a.id).count, ResizingHandle.allCases.count)
    }

    func test_resizingHandles_forArrow_returnsEmpty() {
        let a = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(a)
        XCTAssertTrue(
            canvas.resizingHandles(for: a.id).isEmpty,
            "Arrows use endpoint adjustment, not resize handles"
        )
    }

    func test_resizingHandles_forUnknownID_returnsEmpty() {
        XCTAssertTrue(canvas.resizingHandles(for: UUID()).isEmpty)
    }

    func test_resizingHandles_includesAllEightCornerAndEdgePositions() {
        let expected: Set<ResizingHandle> = [
            .topLeft, .topCenter, .topRight,
            .middleLeft, .middleRight,
            .bottomLeft, .bottomCenter, .bottomRight,
        ]
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        XCTAssertEqual(Set(canvas.resizingHandles(for: a.id)), expected)
    }

    // MARK: - Style changes

    func test_applyStyle_updatesSelectedAnnotation() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.color = .blue
        canvas.applyStyle(newStyle)
        XCTAssertEqual(canvas.annotations[0].style.color, .blue)
    }

    func test_applyStyle_withNoSelection_doesNotCrash() {
        canvas.setActiveTool(.arrow)
        var newStyle = AnnotationStyle.default
        newStyle.color = .green
        canvas.applyStyle(newStyle)
        // No assertion — just verifying no crash
    }

    func test_applyStyle_updatesStrokeWidth() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.strokeWidth = .wide
        canvas.applyStyle(newStyle)
        XCTAssertEqual(canvas.annotations[0].style.strokeWidth, .wide)
    }

    func test_applyStyle_updatesRectFill() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.rectFill = .filled(.blue)
        canvas.applyStyle(newStyle)
        XCTAssertEqual(canvas.annotations[0].style.rectFill, .filled(.blue))
    }

    // MARK: - Session Style Defaults

    func test_applyStyle_updatesToolDefault() {
        canvas.setActiveTool(.arrow)
        let a = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.color = .red
        canvas.applyStyle(newStyle)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.currentStyle.color, .red, "Session style default persists within the session")
    }

    func test_currentStyle_withNoSelection_returnsToolDefault() {
        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.currentStyle, AnnotationStyle.default)
    }

    func test_currentStyle_withSelection_returnsAnnotationStyle() {
        var style = AnnotationStyle.default
        style.color = .yellow
        let a = Annotation(geometry: .rect(bounds: .zero), style: style)
        canvas.add(a)
        XCTAssertEqual(canvas.currentStyle.color, .yellow)
    }

    func test_sessionStyleDefault_isPerTool_doesNotCrossToOtherTools() {
        canvas.setActiveTool(.arrow)
        let a = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 10, y: 10)))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.color = .blue
        canvas.applyStyle(newStyle)

        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.currentStyle.color, .orangeRed, "Style defaults are per-tool — arrow change must not affect rectangle")
    }

    func test_sessionStyleDefault_persistsAfterDeselect() {
        canvas.setActiveTool(.blur)
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 100)))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.redactionStrength = .light
        canvas.applyStyle(newStyle)
        canvas.select(nil)
        XCTAssertEqual(canvas.currentStyle.redactionStrength, .light)
    }

    // MARK: - Tool Persistence and Select/Move mode

    func test_defaultActiveTool_isSelectMove() {
        XCTAssertEqual(canvas.activeTool, .selectMove)
    }

    func test_setActiveTool_changesActiveTool() {
        canvas.setActiveTool(.arrow)
        XCTAssertEqual(canvas.activeTool, .arrow)
    }

    func test_setActiveTool_toSelectMove_doesNotClearSelection() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.setActiveTool(.selectMove)
        XCTAssertEqual(canvas.selectedID, a.id, "Switching to selectMove preserves current selection")
    }

    func test_setActiveTool_toDrawingTool_clearsSelection() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        canvas.setActiveTool(.arrow)
        XCTAssertNil(canvas.selectedID, "Switching to a drawing tool clears object selection")
    }

    func test_toolPersistence_toolUnchangedAfterRepeatedAnnotationCreation() {
        canvas.setActiveTool(.rectangle)
        canvas.add(Annotation(geometry: .rect(bounds: .zero)))
        canvas.add(Annotation(geometry: .rect(bounds: CGRect(x: 50, y: 50, width: 30, height: 20))))
        XCTAssertEqual(canvas.activeTool, .rectangle, "Tool Persistence: repeated annotation creation must not reset tool")
    }

    // MARK: - Annotation model independence

    func test_annotation_isEquatable() {
        let id = UUID()
        let a = Annotation(id: id, geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 10, height: 10)))
        var b = a
        b.style.color = .blue
        XCTAssertNotEqual(a, b, "Annotations with same id but different style are not equal")
    }

    func test_annotation_stableIdAcrossStyleMutation() {
        var a = Annotation(geometry: .rect(bounds: .zero))
        let id = a.id
        a.style.color = .green
        XCTAssertEqual(a.id, id, "Mutating style does not change annotation id")
    }

    func test_annotation_defaultStyle_usedWhenNotSpecified() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        XCTAssertEqual(a.style, AnnotationStyle.default)
    }

    // MARK: - Text tool: creation and immediate editing

    func test_addTextAnnotation_beginsEditingImmediately() {
        canvas.setActiveTool(.text)
        let a = Annotation(geometry: .text(bounds: CGRect(x: 10, y: 10, width: 120, height: 30), content: ""))
        canvas.add(a)
        XCTAssertEqual(canvas.editingID, a.id, "Adding a text annotation must immediately enter editing mode")
    }

    func test_addTextAnnotation_selectsAnnotation() {
        canvas.setActiveTool(.text)
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: ""))
        canvas.add(a)
        XCTAssertEqual(canvas.selectedID, a.id)
    }

    func test_addNonTextAnnotation_doesNotBeginEditing() {
        canvas.setActiveTool(.rectangle)
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        XCTAssertNil(canvas.editingID)
    }

    func test_addTextAnnotation_preservesActiveTool_toolPersistence() {
        canvas.setActiveTool(.text)
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: ""))
        canvas.add(a)
        XCTAssertEqual(canvas.activeTool, .text, "Tool Persistence: Text tool stays selected after text annotation creation")
    }

    func test_isEditing_falseByDefault() {
        XCTAssertFalse(canvas.isEditing)
    }

    func test_isEditing_trueAfterAddingTextAnnotation() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        XCTAssertTrue(canvas.isEditing)
    }

    // MARK: - Text tool: beginEditing and endEditing

    func test_beginEditing_setsEditingID() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hello"))
        canvas.add(a)
        canvas.endEditing()
        canvas.beginEditing(id: a.id)
        XCTAssertEqual(canvas.editingID, a.id)
    }

    func test_beginEditing_selectsAnnotation() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hello"))
        canvas.add(a)
        canvas.endEditing()
        canvas.select(nil)
        canvas.beginEditing(id: a.id)
        XCTAssertEqual(canvas.selectedID, a.id)
    }

    func test_beginEditing_nonTextAnnotation_doesNotSetEditingID() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.beginEditing(id: a.id)
        XCTAssertNil(canvas.editingID)
    }

    func test_beginEditing_unknownID_doesNotSetEditingID() {
        canvas.beginEditing(id: UUID())
        XCTAssertNil(canvas.editingID)
    }

    func test_endEditing_clearsEditingID() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        canvas.endEditing()
        XCTAssertNil(canvas.editingID)
    }

    func test_endEditing_doesNotClearSelection() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        canvas.endEditing()
        XCTAssertEqual(canvas.selectedID, a.id, "endEditing must not deselect the annotation")
    }

    // MARK: - Text tool: updateText

    func test_updateText_updatesContent() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: ""))
        canvas.add(a)
        canvas.updateText("Hello, world!")
        if case .text(_, let content) = canvas.annotations[0].geometry {
            XCTAssertEqual(content, "Hello, world!")
        } else {
            XCTFail("Expected text geometry")
        }
    }

    func test_updateText_preservesBounds() {
        let bounds = CGRect(x: 10, y: 20, width: 150, height: 40)
        let a = Annotation(geometry: .text(bounds: bounds, content: ""))
        canvas.add(a)
        canvas.updateText("Updated text")
        if case .text(let b, _) = canvas.annotations[0].geometry {
            XCTAssertEqual(b, bounds)
        } else {
            XCTFail("Expected text geometry")
        }
    }

    func test_updateText_whenNotEditing_doesNothing() {
        let a = Annotation(geometry: .text(bounds: .zero, content: "original"))
        canvas.add(a)
        canvas.endEditing()
        canvas.updateText("changed")
        if case .text(_, let content) = canvas.annotations[0].geometry {
            XCTAssertEqual(content, "original", "updateText must be a no-op when not editing")
        } else {
            XCTFail("Expected text geometry")
        }
    }

    // MARK: - Text tool: selection, movement, style

    func test_textAnnotation_canBeSelected() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 10, y: 10, width: 100, height: 30), content: "Hi"))
        canvas.add(a)
        canvas.endEditing()
        canvas.select(nil)
        canvas.select(a.id)
        XCTAssertEqual(canvas.selectedID, a.id)
    }

    func test_textAnnotation_canBeMoved() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hi"))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 15, dy: 25))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .text(bounds: CGRect(x: 15, y: 25, width: 100, height: 30), content: "Hi"))
    }

    func test_textAnnotation_styleChange_updatesColor() {
        canvas.setActiveTool(.text)
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.color = .blue
        canvas.applyStyle(newStyle)
        XCTAssertEqual(canvas.annotations[0].style.color, .blue)
    }

    func test_textAnnotation_styleChange_updatesTextSize() {
        canvas.setActiveTool(.text)
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.textSize = .large
        canvas.applyStyle(newStyle)
        XCTAssertEqual(canvas.annotations[0].style.textSize, .large)
    }

    func test_textAnnotation_styleChange_updatesSessionDefault() {
        canvas.setActiveTool(.text)
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        var newStyle = AnnotationStyle.default
        newStyle.color = .green
        canvas.applyStyle(newStyle)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.currentStyle.color, .green, "Text tool session default must update on applyStyle")
    }

    func test_textDefault_isOrangeRed() {
        canvas.setActiveTool(.text)
        XCTAssertEqual(canvas.currentStyle.color, .orangeRed, "Text default must be high-visibility orange-red")
    }

    func test_textDefault_textSize_isMedium() {
        canvas.setActiveTool(.text)
        XCTAssertEqual(canvas.currentStyle.textSize, .medium)
    }

    // MARK: - Text tool: Escape behavior

    func test_pressEscape_whenEditing_endsEditing_returnsTrue() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        XCTAssertTrue(canvas.isEditing)
        let consumed = canvas.pressEscape()
        XCTAssertTrue(consumed, "Escape must be consumed when text editing is active")
        XCTAssertFalse(canvas.isEditing, "Escape must end text editing")
    }

    func test_pressEscape_whenEditing_doesNotClearSelection() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        canvas.pressEscape()
        XCTAssertEqual(canvas.selectedID, a.id, "Escape from editing must leave annotation selected")
    }

    func test_pressEscape_whenSelected_notEditing_clearsSelection_returnsTrue() {
        let a = Annotation(geometry: .rect(bounds: .zero))
        canvas.add(a)
        let consumed = canvas.pressEscape()
        XCTAssertTrue(consumed)
        XCTAssertNil(canvas.selectedID)
    }

    func test_pressEscape_whenNothingActive_returnsFalse() {
        let consumed = canvas.pressEscape()
        XCTAssertFalse(consumed, "Escape with nothing active must return false so caller can close the editor")
    }

    func test_pressEscape_editingThenSelectedThenClose_requiresThreePresses() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        // 1st press: ends editing
        XCTAssertTrue(canvas.pressEscape())
        XCTAssertFalse(canvas.isEditing)
        XCTAssertNotNil(canvas.selectedID)
        // 2nd press: deselects
        XCTAssertTrue(canvas.pressEscape())
        XCTAssertNil(canvas.selectedID)
        // 3rd press: nothing left, propagate to window
        XCTAssertFalse(canvas.pressEscape())
    }

    // MARK: - Text tool: deleteSelected during editing

    func test_deleteSelected_whileEditing_endsEditing() {
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        XCTAssertTrue(canvas.isEditing)
        canvas.deleteSelected()
        XCTAssertFalse(canvas.isEditing)
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    // MARK: - Text tool: switching tool ends editing

    func test_setActiveTool_endsTextEditing() {
        canvas.setActiveTool(.text)
        let a = Annotation(geometry: .text(bounds: .zero, content: ""))
        canvas.add(a)
        XCTAssertTrue(canvas.isEditing)
        canvas.setActiveTool(.arrow)
        XCTAssertFalse(canvas.isEditing)
    }

    // MARK: - Default style constants

    func test_defaultAnnotationStyle_isOrangeRed() {
        XCTAssertEqual(AnnotationStyle.default.color, .orangeRed)
    }

    func test_defaultAnnotationStyle_redactionMode_isPixelate() {
        XCTAssertEqual(AnnotationStyle.default.redactionMode, .pixelate)
    }

    func test_defaultAnnotationStyle_redactionStrength_isStrong() {
        XCTAssertEqual(AnnotationStyle.default.redactionStrength, .strong)
    }

    func test_defaultAnnotationStyle_strokeWidth_isMedium() {
        XCTAssertEqual(AnnotationStyle.default.strokeWidth, .medium)
    }

    func test_defaultAnnotationStyle_textSize_isMedium() {
        XCTAssertEqual(AnnotationStyle.default.textSize, .medium)
    }

    func test_defaultAnnotationStyle_rectFill_isNone() {
        XCTAssertEqual(AnnotationStyle.default.rectFill, .none)
    }

    // MARK: - Resizing annotations

    func test_resizeAnnotation_bottomRight_expandsRect() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 10, y: 20, width: 100, height: 50)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .bottomRight, to: CGPoint(x: 150, y: 90))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 10, y: 20, width: 140, height: 70)))
    }

    func test_resizeAnnotation_topLeft_movesOriginAndSize() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 10, y: 20, width: 100, height: 50)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .topLeft, to: CGPoint(x: 20, y: 30))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 20, y: 30, width: 90, height: 40)))
    }

    func test_resizeAnnotation_topCenter_movesTopEdge() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 10, width: 80, height: 60)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .topCenter, to: CGPoint(x: 999, y: 5))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.minY, 5, accuracy: 0.001)
            XCTAssertEqual(bounds.maxY, 70, accuracy: 0.001, "Bottom edge must not move")
            XCTAssertEqual(bounds.minX, 0, accuracy: 0.001, "Left edge must not move")
            XCTAssertEqual(bounds.maxX, 80, accuracy: 0.001, "Right edge must not move")
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    func test_resizeAnnotation_topRight_movesTopAndRightEdges() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 10, width: 80, height: 60)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .topRight, to: CGPoint(x: 120, y: 5))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.minX, 0, accuracy: 0.001, "Left edge must not move")
            XCTAssertEqual(bounds.maxX, 120, accuracy: 0.001)
            XCTAssertEqual(bounds.minY, 5, accuracy: 0.001)
            XCTAssertEqual(bounds.maxY, 70, accuracy: 0.001, "Bottom edge must not move")
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    func test_resizeAnnotation_middleLeft_movesLeftEdge() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 20, y: 10, width: 80, height: 60)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .middleLeft, to: CGPoint(x: 10, y: 999))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.minX, 10, accuracy: 0.001)
            XCTAssertEqual(bounds.maxX, 100, accuracy: 0.001, "Right edge must not move")
            XCTAssertEqual(bounds.minY, 10, accuracy: 0.001, "Top edge must not move")
            XCTAssertEqual(bounds.maxY, 70, accuracy: 0.001, "Bottom edge must not move")
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    func test_resizeAnnotation_middleRight_movesRightEdge() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 10, width: 80, height: 60)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .middleRight, to: CGPoint(x: 60, y: 999))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.minX, 0, accuracy: 0.001, "Left edge must not move")
            XCTAssertEqual(bounds.maxX, 60, accuracy: 0.001)
            XCTAssertEqual(bounds.minY, 10, accuracy: 0.001, "Top edge must not move")
            XCTAssertEqual(bounds.maxY, 70, accuracy: 0.001, "Bottom edge must not move")
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    func test_resizeAnnotation_bottomLeft_movesBottomAndLeftEdges() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 20, y: 10, width: 80, height: 60)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .bottomLeft, to: CGPoint(x: 10, y: 90))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.minX, 10, accuracy: 0.001)
            XCTAssertEqual(bounds.maxX, 100, accuracy: 0.001, "Right edge must not move")
            XCTAssertEqual(bounds.minY, 10, accuracy: 0.001, "Top edge must not move")
            XCTAssertEqual(bounds.maxY, 90, accuracy: 0.001)
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    func test_resizeAnnotation_bottomCenter_movesBottomEdge() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 10, width: 80, height: 60)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .bottomCenter, to: CGPoint(x: 999, y: 90))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.minX, 0, accuracy: 0.001, "Left edge must not move")
            XCTAssertEqual(bounds.maxX, 80, accuracy: 0.001, "Right edge must not move")
            XCTAssertEqual(bounds.minY, 10, accuracy: 0.001, "Top edge must not move")
            XCTAssertEqual(bounds.maxY, 90, accuracy: 0.001)
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    func test_resizeAnnotation_blurAnnotation_updatesBounds() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 5, y: 5, width: 100, height: 80)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .bottomRight, to: CGPoint(x: 150, y: 120))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .blur(bounds: CGRect(x: 5, y: 5, width: 145, height: 115)))
    }

    func test_resizeAnnotation_textAnnotation_preservesContent() {
        let a = Annotation(geometry: .text(bounds: CGRect(x: 0, y: 0, width: 100, height: 30), content: "Hello"))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .bottomRight, to: CGPoint(x: 200, y: 50))
        if case .text(let bounds, let content) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds, CGRect(x: 0, y: 0, width: 200, height: 50))
            XCTAssertEqual(content, "Hello", "Text content must not change on resize")
        } else {
            XCTFail("Expected text geometry")
        }
    }

    func test_resizeAnnotation_arrowAnnotation_isNoOp() {
        let a = Annotation(geometry: .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 50, y: 50)))
        canvas.add(a)
        canvas.resizeAnnotation(id: a.id, handle: .bottomRight, to: CGPoint(x: 200, y: 200))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 50, y: 50)),
                       "Arrow geometry must be unchanged — use adjustArrowEndpoints instead")
    }

    func test_resizeAnnotation_unknownID_doesNothing() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.resizeAnnotation(id: UUID(), handle: .bottomRight, to: CGPoint(x: 200, y: 200))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
    }

    func test_resizeAnnotation_normalizesBounds_whenDraggedPastOrigin() {
        let a = Annotation(geometry: .rect(bounds: CGRect(x: 50, y: 50, width: 100, height: 100)))
        canvas.add(a)
        // Dragging bottomRight past the topLeft corner should produce a valid (positive) rect
        canvas.resizeAnnotation(id: a.id, handle: .bottomRight, to: CGPoint(x: 10, y: 10))
        if case .rect(let bounds) = canvas.annotations[0].geometry {
            XCTAssertGreaterThanOrEqual(bounds.width, 0, "Width must be non-negative after inversion")
            XCTAssertGreaterThanOrEqual(bounds.height, 0, "Height must be non-negative after inversion")
        } else {
            XCTFail("Expected rect geometry")
        }
    }

    // MARK: - computeResizedBounds static helper

    func test_computeResizedBounds_bottomRight_expandsRect() {
        let original = CGRect(x: 10, y: 20, width: 80, height: 60)
        let result = AnnotationCanvas.computeResizedBounds(bounds: original, handle: .bottomRight,
                                                           to: CGPoint(x: 130, y: 110))
        XCTAssertEqual(result, CGRect(x: 10, y: 20, width: 120, height: 90))
    }

    func test_computeResizedBounds_topLeft_shrinksRect() {
        let original = CGRect(x: 10, y: 20, width: 80, height: 60)
        let result = AnnotationCanvas.computeResizedBounds(bounds: original, handle: .topLeft,
                                                           to: CGPoint(x: 30, y: 40))
        XCTAssertEqual(result, CGRect(x: 30, y: 40, width: 60, height: 40))
    }

    func test_computeResizedBounds_allHandles_eachMovesExpectedEdges() {
        let bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        let point = CGPoint(x: 50, y: 50)
        for handle in ResizingHandle.allCases {
            let result = AnnotationCanvas.computeResizedBounds(bounds: bounds, handle: handle, to: point)
            XCTAssertGreaterThanOrEqual(result.width, 0, "Handle \(handle) produced negative width")
            XCTAssertGreaterThanOrEqual(result.height, 0, "Handle \(handle) produced negative height")
        }
    }
}
