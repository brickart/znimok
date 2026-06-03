import XCTest
import CoreGraphics
@testable import Znymok

final class ArrowToolTests: XCTestCase {

    var canvas: AnnotationCanvas!

    override func setUp() {
        super.setUp()
        canvas = AnnotationCanvas()
        canvas.setActiveTool(.arrow)
    }

    // MARK: - Arrow creation

    func test_arrowCreation_addsAnnotationWithCorrectGeometry() {
        let start = CGPoint(x: 10, y: 20)
        let end = CGPoint(x: 100, y: 80)
        let arrow = Annotation(geometry: .arrow(start: start, end: end))
        canvas.add(arrow)
        XCTAssertEqual(canvas.annotations.count, 1)
        XCTAssertEqual(canvas.annotations[0].geometry, .arrow(start: start, end: end))
    }

    func test_arrowCreation_storesExactEndpoints() {
        let start = CGPoint(x: 5, y: 15)
        let end = CGPoint(x: 200, y: 150)
        let arrow = Annotation(geometry: .arrow(start: start, end: end))
        canvas.add(arrow)
        guard case .arrow(let s, let e) = canvas.annotations[0].geometry else {
            return XCTFail("Expected arrow geometry")
        }
        XCTAssertEqual(s, start)
        XCTAssertEqual(e, end)
    }

    func test_arrowCreation_isSelectedAfterAdd() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        XCTAssertEqual(canvas.selectedID, arrow.id)
    }

    // MARK: - Tool Persistence

    func test_toolPersistence_arrowRemainsActiveAfterCreation() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        XCTAssertEqual(canvas.activeTool, .arrow, "Tool Persistence: Arrow must stay active after annotation creation")
    }

    func test_toolPersistence_repeatedArrowCreationKeepsArrowActive() {
        canvas.add(Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 30, y: 30))))
        canvas.add(Annotation(geometry: .arrow(start: CGPoint(x: 50, y: 50), end: CGPoint(x: 100, y: 20))))
        XCTAssertEqual(canvas.activeTool, .arrow)
    }

    // MARK: - Arrow selection

    func test_arrowSelection_canSelectArrow() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        canvas.select(nil)
        canvas.select(arrow.id)
        XCTAssertEqual(canvas.selectedID, arrow.id)
    }

    func test_arrowSelection_canDeselect() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        canvas.select(nil)
        XCTAssertNil(canvas.selectedID)
    }

    // MARK: - Arrow movement

    func test_arrowMovement_shiftsStartAndEndPoints() {
        let arrow = Annotation(geometry: .arrow(start: CGPoint(x: 10, y: 20), end: CGPoint(x: 60, y: 70)))
        canvas.add(arrow)
        canvas.moveSelected(by: CGVector(dx: 15, dy: -5))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .arrow(start: CGPoint(x: 25, y: 15), end: CGPoint(x: 75, y: 65)))
    }

    func test_arrowMovement_preservesArrowLength() {
        let arrow = Annotation(geometry: .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 0)))
        canvas.add(arrow)
        canvas.moveSelected(by: CGVector(dx: 50, dy: 50))
        guard case .arrow(let s, let e) = canvas.annotations[0].geometry else {
            return XCTFail("Expected arrow geometry")
        }
        let length = sqrt(pow(e.x - s.x, 2) + pow(e.y - s.y, 2))
        XCTAssertEqual(length, 100, accuracy: 0.001, "Arrow length must be preserved on move")
    }

    // MARK: - Arrow endpoint adjustment

    func test_adjustArrowEndpoints_changesStartOnly() {
        let arrow = Annotation(geometry: .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 100)))
        canvas.add(arrow)
        canvas.adjustArrowEndpoints(id: arrow.id, start: CGPoint(x: 20, y: 30))
        guard case .arrow(let s, let e) = canvas.annotations[0].geometry else {
            return XCTFail("Expected arrow geometry")
        }
        XCTAssertEqual(s, CGPoint(x: 20, y: 30))
        XCTAssertEqual(e, CGPoint(x: 100, y: 100), "End point must be preserved when only start is adjusted")
    }

    func test_adjustArrowEndpoints_changesEndOnly() {
        let arrow = Annotation(geometry: .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 100)))
        canvas.add(arrow)
        canvas.adjustArrowEndpoints(id: arrow.id, end: CGPoint(x: 200, y: 50))
        guard case .arrow(let s, let e) = canvas.annotations[0].geometry else {
            return XCTFail("Expected arrow geometry")
        }
        XCTAssertEqual(s, CGPoint(x: 0, y: 0), "Start point must be preserved when only end is adjusted")
        XCTAssertEqual(e, CGPoint(x: 200, y: 50))
    }

    func test_adjustArrowEndpoints_changesBothEndpoints() {
        let arrow = Annotation(geometry: .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 100, y: 100)))
        canvas.add(arrow)
        canvas.adjustArrowEndpoints(id: arrow.id, start: CGPoint(x: 10, y: 15), end: CGPoint(x: 90, y: 85))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .arrow(start: CGPoint(x: 10, y: 15), end: CGPoint(x: 90, y: 85)))
    }

    func test_adjustArrowEndpoints_nilArguments_preservesBothPoints() {
        let arrow = Annotation(geometry: .arrow(start: CGPoint(x: 5, y: 10), end: CGPoint(x: 55, y: 60)))
        canvas.add(arrow)
        canvas.adjustArrowEndpoints(id: arrow.id)
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .arrow(start: CGPoint(x: 5, y: 10), end: CGPoint(x: 55, y: 60)))
    }

    func test_adjustArrowEndpoints_unknownID_doesNothing() {
        let arrow = Annotation(geometry: .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        canvas.adjustArrowEndpoints(id: UUID(), start: CGPoint(x: 99, y: 99))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .arrow(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 50, y: 50)))
    }

    func test_adjustArrowEndpoints_onNonArrow_doesNothing() {
        let rect = Annotation(geometry: .rect(bounds: CGRect(x: 10, y: 10, width: 80, height: 60)))
        canvas.add(rect)
        canvas.adjustArrowEndpoints(id: rect.id, start: CGPoint(x: 99, y: 99))
        XCTAssertEqual(canvas.annotations[0].geometry,
                       .rect(bounds: CGRect(x: 10, y: 10, width: 80, height: 60)))
    }

    func test_adjustArrowEndpoints_preservesOtherAnnotations() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        let rect = Annotation(geometry: .rect(bounds: CGRect(x: 100, y: 100, width: 40, height: 40)))
        canvas.add(arrow)
        canvas.add(rect)
        canvas.adjustArrowEndpoints(id: arrow.id, end: CGPoint(x: 75, y: 25))
        XCTAssertEqual(canvas.annotations[1].geometry,
                       .rect(bounds: CGRect(x: 100, y: 100, width: 40, height: 40)))
    }

    // MARK: - Arrow style changes

    func test_arrowStyleChange_color() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        var style = AnnotationStyle.default
        style.color = .blue
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.color, .blue)
    }

    func test_arrowStyleChange_strokeWidth() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        var style = AnnotationStyle.default
        style.strokeWidth = .wide
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.strokeWidth, .wide)
    }

    func test_arrowDefaultStyle_colorIsOrangeRed() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        XCTAssertEqual(arrow.style.color, .orangeRed, "Arrow default color must be high-visibility orange-red (PRD #61)")
    }

    func test_arrowDefaultStyle_strokeWidthIsMedium() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        XCTAssertEqual(arrow.style.strokeWidth, .medium, "Arrow default stroke must be readable medium (PRD #62)")
    }

    // MARK: - Session Style Defaults

    func test_sessionStyleDefault_persistsAfterArrowDeselect() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        var style = AnnotationStyle.default
        style.color = .red
        canvas.applyStyle(style)
        canvas.select(nil)
        XCTAssertEqual(canvas.currentStyle.color, .red, "Session default must persist after arrow is deselected")
    }

    func test_sessionStyleDefault_persistsAfterArrowDeleted() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        var style = AnnotationStyle.default
        style.color = .green
        canvas.applyStyle(style)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.currentStyle.color, .green, "Session default survives annotation deletion")
    }

    func test_sessionStyleDefault_doesNotCrossToOtherTools() {
        let arrow = Annotation(geometry: .arrow(start: .zero, end: CGPoint(x: 50, y: 50)))
        canvas.add(arrow)
        var style = AnnotationStyle.default
        style.color = .yellow
        canvas.applyStyle(style)
        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.currentStyle.color, .orangeRed, "Arrow session default must not bleed to rectangle tool")
    }

    // MARK: - Shift Constraints

    func test_shiftConstraint_noShift_returnsRawEndpoint() {
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 0, y: 0),
            to: CGPoint(x: 80, y: 45),
            shiftHeld: false
        )
        XCTAssertEqual(result, CGPoint(x: 80, y: 45))
    }

    func test_shiftConstraint_horizontal_snapsToPureHorizontal() {
        // |dx|=100 > 2*|dy|=20 → horizontal
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 0, y: 0),
            to: CGPoint(x: 100, y: 10),
            shiftHeld: true
        )
        XCTAssertEqual(result, CGPoint(x: 100, y: 0))
    }

    func test_shiftConstraint_horizontal_negativeXDirection() {
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 50, y: 50),
            to: CGPoint(x: -50, y: 40),
            shiftHeld: true
        )
        // dx=-100, dy=-10 → horizontal → y stays at start.y=50
        XCTAssertEqual(result, CGPoint(x: -50, y: 50))
    }

    func test_shiftConstraint_vertical_snapsToPureVertical() {
        // |dy|=100 > 2*|dx|=20 → vertical
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 0, y: 0),
            to: CGPoint(x: 10, y: 100),
            shiftHeld: true
        )
        XCTAssertEqual(result, CGPoint(x: 0, y: 100))
    }

    func test_shiftConstraint_vertical_negativeYDirection() {
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 30, y: 80),
            to: CGPoint(x: 35, y: 10),
            shiftHeld: true
        )
        // dx=5, dy=-70 → |dy|=70 > 2*|dx|=10 → vertical → x stays at start.x=30
        XCTAssertEqual(result, CGPoint(x: 30, y: 10))
    }

    func test_shiftConstraint_diagonal45_exactlyEqual() {
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 0, y: 0),
            to: CGPoint(x: 100, y: 100),
            shiftHeld: true
        )
        XCTAssertEqual(result, CGPoint(x: 100, y: 100))
    }

    func test_shiftConstraint_diagonal_asymmetric_usesMinMagnitude() {
        // dx=100, dy=80: not horizontal (100 < 2*80), not vertical → diagonal
        // magnitude = min(100,80) = 80 → result = (80, 80)
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 0, y: 0),
            to: CGPoint(x: 100, y: 80),
            shiftHeld: true
        )
        XCTAssertEqual(result, CGPoint(x: 80, y: 80))
    }

    func test_shiftConstraint_diagonal135_negativeXPositiveY() {
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 0, y: 0),
            to: CGPoint(x: -100, y: 100),
            shiftHeld: true
        )
        XCTAssertEqual(result, CGPoint(x: -100, y: 100))
    }

    func test_shiftConstraint_diagonal225_negativeXNegativeY() {
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 50, y: 50),
            to: CGPoint(x: -50, y: -50),
            shiftHeld: true
        )
        // dx=-100, dy=-100 → diagonal, magnitude=100
        XCTAssertEqual(result, CGPoint(x: -50, y: -50))
    }

    func test_shiftConstraint_fromNonOrigin_constrainsRelativeToStart() {
        // start=(100,100), end=(200,110): dx=100, dy=10 → horizontal → y stays at start.y=100
        let result = AnnotationCanvas.constrainedEndpoint(
            from: CGPoint(x: 100, y: 100),
            to: CGPoint(x: 200, y: 110),
            shiftHeld: true
        )
        XCTAssertEqual(result, CGPoint(x: 200, y: 100))
    }

    func test_shiftConstraint_zeroMovement_returnsRawEndpoint() {
        let start = CGPoint(x: 50, y: 50)
        let result = AnnotationCanvas.constrainedEndpoint(from: start, to: start, shiftHeld: true)
        XCTAssertEqual(result, start)
    }
}
