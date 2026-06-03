import XCTest
@testable import Znymok

final class RectangleToolTests: XCTestCase {

    var canvas: AnnotationCanvas!
    var tool: RectangleTool!

    override func setUp() {
        super.setUp()
        canvas = AnnotationCanvas()
        tool = RectangleTool()
    }

    // MARK: - Draft bounds during drag

    func test_beginDrag_setsDraftBounds() {
        tool.beginDrag(at: CGPoint(x: 10, y: 20))
        XCTAssertNotNil(tool.draftBounds)
    }

    func test_newTool_draftBoundsIsNil() {
        XCTAssertNil(tool.draftBounds)
    }

    func test_updateDrag_updatesDraftBounds() {
        tool.beginDrag(at: CGPoint(x: 0, y: 0))
        tool.updateDrag(to: CGPoint(x: 100, y: 50))
        XCTAssertEqual(tool.draftBounds, CGRect(x: 0, y: 0, width: 100, height: 50))
    }

    func test_updateDrag_withoutBeginDrag_doesNothing() {
        tool.updateDrag(to: CGPoint(x: 100, y: 50))
        XCTAssertNil(tool.draftBounds)
    }

    func test_endDrag_clearsDraftBounds() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        XCTAssertNil(tool.draftBounds)
    }

    // MARK: - Rectangle creation

    func test_endDrag_createsAnnotationOnCanvas() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        let annotation = tool.endDrag(to: CGPoint(x: 80, y: 60), canvas: canvas)
        XCTAssertNotNil(annotation)
        XCTAssertEqual(canvas.annotations.count, 1)
    }

    func test_endDrag_createsRectGeometry() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: CGPoint(x: 10, y: 20))
        let annotation = tool.endDrag(to: CGPoint(x: 110, y: 70), canvas: canvas)
        guard let annotation else { return XCTFail("Expected non-nil annotation") }
        XCTAssertEqual(annotation.geometry, .rect(bounds: CGRect(x: 10, y: 20, width: 100, height: 50)))
    }

    func test_endDrag_selectsCreatedAnnotation() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        let annotation = tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        XCTAssertEqual(canvas.selectedID, annotation?.id)
    }

    func test_endDrag_returnsNilForZeroWidth() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: CGPoint(x: 50, y: 50))
        let annotation = tool.endDrag(to: CGPoint(x: 50, y: 100), canvas: canvas)
        XCTAssertNil(annotation)
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_endDrag_returnsNilForZeroHeight() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: CGPoint(x: 50, y: 50))
        let annotation = tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        XCTAssertNil(annotation)
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_endDrag_withoutBeginDrag_returnsNil() {
        let annotation = tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        XCTAssertNil(annotation)
    }

    // MARK: - Normalized bounds (drag in any direction)

    func test_computeBounds_dragRightDown_normalized() {
        let rect = RectangleTool.computeBounds(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 110, y: 60), shiftConstrained: false)
        XCTAssertEqual(rect, CGRect(x: 10, y: 10, width: 100, height: 50))
    }

    func test_computeBounds_dragLeftUp_normalized() {
        let rect = RectangleTool.computeBounds(from: CGPoint(x: 110, y: 60), to: CGPoint(x: 10, y: 10), shiftConstrained: false)
        XCTAssertEqual(rect, CGRect(x: 10, y: 10, width: 100, height: 50))
    }

    func test_computeBounds_dragLeftDown_normalized() {
        let rect = RectangleTool.computeBounds(from: CGPoint(x: 100, y: 10), to: CGPoint(x: 10, y: 60), shiftConstrained: false)
        XCTAssertEqual(rect, CGRect(x: 10, y: 10, width: 90, height: 50))
    }

    func test_computeBounds_dragRightUp_normalized() {
        let rect = RectangleTool.computeBounds(from: CGPoint(x: 10, y: 60), to: CGPoint(x: 100, y: 10), shiftConstrained: false)
        XCTAssertEqual(rect, CGRect(x: 10, y: 10, width: 90, height: 50))
    }

    // MARK: - Shift constraint (square)

    func test_computeBounds_shiftConstrained_widerThanTall_producesSquare() {
        let rect = RectangleTool.computeBounds(from: .zero, to: CGPoint(x: 100, y: 60), shiftConstrained: true)
        XCTAssertEqual(rect.width, rect.height, "Shift constraint must produce a square")
        XCTAssertEqual(rect.width, 100)
    }

    func test_computeBounds_shiftConstrained_tallerThanWide_producesSquare() {
        let rect = RectangleTool.computeBounds(from: .zero, to: CGPoint(x: 40, y: 90), shiftConstrained: true)
        XCTAssertEqual(rect.width, rect.height)
        XCTAssertEqual(rect.width, 90)
    }

    func test_computeBounds_shiftConstrained_dragLeftUp_producesSquare() {
        let rect = RectangleTool.computeBounds(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 30, y: 20), shiftConstrained: true)
        XCTAssertEqual(rect.width, rect.height)
        XCTAssertEqual(rect.width, 80)
    }

    func test_endDrag_shiftConstrained_createsSquare() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        let annotation = tool.endDrag(to: CGPoint(x: 120, y: 80), shiftConstrained: true, canvas: canvas)
        guard case .rect(let bounds) = annotation?.geometry else { return XCTFail("Expected rect geometry") }
        XCTAssertEqual(bounds.width, bounds.height)
    }

    func test_updateDrag_shiftConstrained_updatesDraftBoundsAsSquare() {
        tool.beginDrag(at: .zero)
        tool.updateDrag(to: CGPoint(x: 100, y: 60), shiftConstrained: true)
        guard let draft = tool.draftBounds else { return XCTFail("Expected draft bounds") }
        XCTAssertEqual(draft.width, draft.height)
    }

    // MARK: - Tool Persistence

    func test_endDrag_rectangleToolRemainsActive() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        XCTAssertEqual(canvas.activeTool, .rectangle, "Tool Persistence: Rectangle stays active after annotation creation")
    }

    func test_endDrag_repeatedCreation_preservesTool() {
        canvas.setActiveTool(.rectangle)
        for i in 0..<3 {
            tool.beginDrag(at: CGPoint(x: i * 10, y: 0))
            tool.endDrag(to: CGPoint(x: i * 10 + 80, y: 50), canvas: canvas)
        }
        XCTAssertEqual(canvas.activeTool, .rectangle)
    }

    // MARK: - Session Style Defaults

    func test_endDrag_usesCanvasCurrentStyle() {
        canvas.setActiveTool(.rectangle)
        var style = AnnotationStyle.default
        style.color = .blue
        canvas.applyStyle(style)
        tool.beginDrag(at: .zero)
        let annotation = tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        XCTAssertEqual(annotation?.style.color, .blue, "New rectangle uses the session default style")
    }

    func test_applyStyle_toSelectedRect_updatesSessionDefault() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        var newStyle = AnnotationStyle.default
        newStyle.color = .green
        canvas.applyStyle(newStyle)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.currentStyle.color, .green, "Session style default persists for Rectangle after selection cleared")
    }

    func test_rectangleSessionDefault_doesNotAffectOtherTools() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        var newStyle = AnnotationStyle.default
        newStyle.color = .yellow
        canvas.applyStyle(newStyle)
        canvas.setActiveTool(.arrow)
        XCTAssertEqual(canvas.currentStyle.color, .orangeRed, "Rectangle style default must not bleed into other tools")
    }

    // MARK: - Rectangle defaults

    func test_rectangleDefaultStyle_isOrangeRed() {
        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.currentStyle.color, .orangeRed)
    }

    func test_rectangleDefaultStyle_strokeWidth_isMedium() {
        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.currentStyle.strokeWidth, .medium)
    }

    func test_rectangleDefaultStyle_fillIsNone() {
        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.currentStyle.rectFill, .none)
    }

    // MARK: - Fill choices

    func test_applyStyle_fillFilled_updatesAnnotation() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        var style = AnnotationStyle.default
        style.rectFill = .filled(.blue)
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.rectFill, .filled(.blue))
    }

    func test_applyStyle_fillNone_updatesAnnotation() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        var style = AnnotationStyle.default
        style.rectFill = .filled(.red)
        canvas.applyStyle(style)
        style.rectFill = .none
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.rectFill, .none)
    }

    func test_fillFilled_allPresetColors() {
        let colors: [AnnotationColor] = [.orangeRed, .red, .yellow, .green, .blue, .white, .black]
        for color in colors {
            XCTAssertEqual(RectFill.filled(color), .filled(color), "filled(\(color)) must be a valid fill choice")
        }
    }

    // MARK: - Stroke width choices

    func test_applyStyle_discreteStrokeWidths() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        for width in StrokeWidth.allCases {
            var style = AnnotationStyle.default
            style.strokeWidth = width
            canvas.applyStyle(style)
            XCTAssertEqual(canvas.annotations[0].style.strokeWidth, width)
        }
    }

    // MARK: - Select, move, resize, delete

    func test_canSelectCreatedRectangle() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        let annotation = tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)!
        canvas.select(nil)
        canvas.setActiveTool(.selectMove)
        canvas.select(annotation.id)
        XCTAssertEqual(canvas.selectedID, annotation.id)
    }

    func test_canMoveCreatedRectangle() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: CGPoint(x: 0, y: 0))
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        canvas.moveSelected(by: CGVector(dx: 10, dy: 20))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 10, y: 20, width: 100, height: 50)))
    }

    func test_canDeleteCreatedRectangle() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)
        canvas.deleteSelected()
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_createdRectangle_hasResizingHandles() {
        canvas.setActiveTool(.rectangle)
        tool.beginDrag(at: .zero)
        let annotation = tool.endDrag(to: CGPoint(x: 100, y: 50), canvas: canvas)!
        XCTAssertEqual(canvas.resizingHandles(for: annotation.id).count, ResizingHandle.allCases.count)
    }

    func test_canSelectRectangleTool() {
        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.activeTool, .rectangle)
    }
}
