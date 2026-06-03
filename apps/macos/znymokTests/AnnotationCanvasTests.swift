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
}
