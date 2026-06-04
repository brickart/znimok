import XCTest
@testable import Znymok

final class ManualRedactionTests: XCTestCase {

    var canvas: AnnotationCanvas!

    override func setUp() {
        super.setUp()
        canvas = AnnotationCanvas()
        canvas.setActiveTool(.blur)
    }

    // MARK: - Tool activation

    func test_blurTool_canBeActivated() {
        XCTAssertEqual(canvas.activeTool, .blur)
    }

    func test_blurTool_switchingBack_resetsActiveTool() {
        canvas.setActiveTool(.rectangle)
        XCTAssertNotEqual(canvas.activeTool, .blur)
        canvas.setActiveTool(.blur)
        XCTAssertEqual(canvas.activeTool, .blur)
    }

    // MARK: - Creating redaction annotations

    func test_createRedaction_addsBlurGeometry() {
        let bounds = CGRect(x: 10, y: 20, width: 100, height: 50)
        canvas.add(Annotation(geometry: .blur(bounds: bounds)))
        XCTAssertEqual(canvas.annotations.count, 1)
        if case .blur(let b) = canvas.annotations[0].geometry {
            XCTAssertEqual(b, bounds)
        } else {
            XCTFail("Expected blur geometry")
        }
    }

    func test_createRedaction_selectsAnnotation() {
        let redaction = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(redaction)
        XCTAssertEqual(canvas.selectedID, redaction.id)
    }

    func test_createMultipleRedactions_allPersist() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 50, height: 50)))
        let b = Annotation(geometry: .blur(bounds: CGRect(x: 100, y: 100, width: 60, height: 40)))
        canvas.add(a)
        canvas.add(b)
        XCTAssertEqual(canvas.annotations.count, 2)
        XCTAssertTrue(canvas.annotations.allSatisfy {
            if case .blur = $0.geometry { return true }
            return false
        })
    }

    // MARK: - Selection

    func test_redaction_canBeSelected() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.select(nil)
        canvas.select(a.id)
        XCTAssertEqual(canvas.selectedID, a.id)
    }

    func test_redaction_canBeDeselected() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.select(nil)
        XCTAssertNil(canvas.selectedID)
    }

    // MARK: - Movement

    func test_redaction_canBeMoved() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 10, y: 20, width: 80, height: 60)))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 15, dy: -10))
        if case .blur(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.origin.x, 25, accuracy: 0.001)
            XCTAssertEqual(bounds.origin.y, 10, accuracy: 0.001)
        } else {
            XCTFail("Expected blur geometry")
        }
    }

    func test_redaction_movement_preservesSize() {
        let original = CGRect(x: 0, y: 0, width: 120, height: 80)
        let a = Annotation(geometry: .blur(bounds: original))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 50, dy: 50))
        if case .blur(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.size, original.size)
        } else {
            XCTFail("Expected blur geometry")
        }
    }

    // MARK: - Resizing

    func test_redaction_supportsResizing() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 80)))
        XCTAssertTrue(a.geometry.supportsResizing)
    }

    func test_redaction_hasEightResizingHandles() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 80)))
        canvas.add(a)
        let handles = canvas.resizingHandles(for: a.id)
        XCTAssertEqual(handles.count, ResizingHandle.allCases.count)
    }

    // MARK: - Deletion

    func test_redaction_canBeDeleted() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.deleteSelected()
        XCTAssertTrue(canvas.annotations.isEmpty)
    }

    func test_redaction_delete_clearsSelection() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.deleteSelected()
        XCTAssertNil(canvas.selectedID)
    }

    func test_redaction_delete_preservesOtherAnnotations() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 50, height: 50)))
        let b = Annotation(geometry: .blur(bounds: CGRect(x: 100, y: 100, width: 60, height: 40)))
        canvas.add(a)
        canvas.add(b)
        canvas.select(a.id)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.annotations.count, 1)
        XCTAssertEqual(canvas.annotations[0].id, b.id)
    }

    // MARK: - Default style: Pixelate + Strong

    func test_defaultRedactionMode_isPixelate() {
        let redaction = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        XCTAssertEqual(redaction.style.redactionMode, .pixelate)
    }

    func test_defaultRedactionStrength_isStrong() {
        let redaction = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        XCTAssertEqual(redaction.style.redactionStrength, .strong)
    }

    func test_blurToolDefault_mode_isPixelate() {
        XCTAssertEqual(canvas.currentStyle.redactionMode, .pixelate)
    }

    func test_blurToolDefault_strength_isStrong() {
        XCTAssertEqual(canvas.currentStyle.redactionStrength, .strong)
    }

    // MARK: - Mode choices

    func test_redactionMode_pixelateChoice_appliedToAnnotation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionMode = .pixelate
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.redactionMode, .pixelate)
    }

    func test_redactionMode_blurChoice_appliedToAnnotation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionMode = .blur
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.redactionMode, .blur)
    }

    // MARK: - Strength choices

    func test_redactionStrength_lightChoice_appliedToAnnotation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionStrength = .light
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.redactionStrength, .light)
    }

    func test_redactionStrength_mediumChoice_appliedToAnnotation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionStrength = .medium
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.redactionStrength, .medium)
    }

    func test_redactionStrength_strongChoice_appliedToAnnotation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionStrength = .strong
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.annotations[0].style.redactionStrength, .strong)
    }

    func test_redactionStrength_allThreeChoicesExist() {
        XCTAssertEqual(RedactionStrength.allCases.count, 3)
        XCTAssertTrue(RedactionStrength.allCases.contains(.light))
        XCTAssertTrue(RedactionStrength.allCases.contains(.medium))
        XCTAssertTrue(RedactionStrength.allCases.contains(.strong))
    }

    func test_redactionMode_bothChoicesExist() {
        XCTAssertEqual(RedactionMode.allCases.count, 2)
        XCTAssertTrue(RedactionMode.allCases.contains(.pixelate))
        XCTAssertTrue(RedactionMode.allCases.contains(.blur))
    }

    // MARK: - Tool Persistence

    func test_toolPersistence_blurRemainsAfterCreation() {
        canvas.add(Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50))))
        XCTAssertEqual(canvas.activeTool, .blur,
                       "Tool Persistence: Blur must remain selected after creating a redaction annotation")
    }

    func test_toolPersistence_blurRemainsAfterRepeatedCreation() {
        canvas.add(Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 50, height: 30))))
        canvas.add(Annotation(geometry: .blur(bounds: CGRect(x: 100, y: 100, width: 60, height: 40))))
        XCTAssertEqual(canvas.activeTool, .blur,
                       "Tool Persistence: Blur stays selected after repeated redaction creation")
    }

    // MARK: - Session Style Defaults

    func test_sessionStyleDefault_modeUpdatedByApplyStyle() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionMode = .blur
        canvas.applyStyle(style)
        canvas.select(nil)
        XCTAssertEqual(canvas.currentStyle.redactionMode, .blur,
                       "Session Style Default: mode change must persist after deselect")
    }

    func test_sessionStyleDefault_strengthUpdatedByApplyStyle() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionStrength = .light
        canvas.applyStyle(style)
        canvas.select(nil)
        XCTAssertEqual(canvas.currentStyle.redactionStrength, .light,
                       "Session Style Default: strength change must persist after deselect")
    }

    func test_sessionStyleDefault_doesNotCrossToOtherTools() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionStrength = .light
        canvas.applyStyle(style)

        canvas.setActiveTool(.rectangle)
        XCTAssertEqual(canvas.currentStyle.redactionStrength, .strong,
                       "Blur's strength default must not leak into rectangle tool's session default")
    }

    func test_sessionStyleDefault_appliedToNextAnnotation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionMode = .blur
        style.redactionStrength = .medium
        canvas.applyStyle(style)
        canvas.deleteSelected()

        XCTAssertEqual(canvas.currentStyle.redactionMode, .blur,
                       "Session default mode should remain after deleting the annotation that set it")
        XCTAssertEqual(canvas.currentStyle.redactionStrength, .medium,
                       "Session default strength should remain after deleting the annotation that set it")
    }

    // MARK: - Pre-export editability

    func test_redaction_remainsEditableAfterCreation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        canvas.moveSelected(by: CGVector(dx: 10, dy: 10))
        if case .blur(let bounds) = canvas.annotations[0].geometry {
            XCTAssertEqual(bounds.origin.x, 10, accuracy: 0.001,
                           "Redaction must remain movable (editable) after creation, before export")
        } else {
            XCTFail("Expected blur geometry after move")
        }
    }

    func test_redaction_styleRemainsEditableAfterCreation() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 100, height: 50)))
        canvas.add(a)
        var style = canvas.currentStyle
        style.redactionMode = .blur
        style.redactionStrength = .light
        canvas.applyStyle(style)
        XCTAssertEqual(canvas.selectedAnnotation?.style.redactionMode, .blur,
                       "Redaction mode must remain editable after creation")
        XCTAssertEqual(canvas.selectedAnnotation?.style.redactionStrength, .light,
                       "Redaction strength must remain editable after creation")
    }

    func test_multipleRedactions_eachRemainsIndependentlyEditable() {
        let a = Annotation(geometry: .blur(bounds: CGRect(x: 0, y: 0, width: 50, height: 30)))
        let b = Annotation(geometry: .blur(bounds: CGRect(x: 100, y: 100, width: 60, height: 40)))
        canvas.add(a)
        canvas.add(b)

        canvas.select(a.id)
        var styleA = canvas.currentStyle
        styleA.redactionStrength = .light
        canvas.applyStyle(styleA)

        canvas.select(b.id)
        var styleB = canvas.currentStyle
        styleB.redactionStrength = .medium
        canvas.applyStyle(styleB)

        XCTAssertEqual(canvas.annotations.first { $0.id == a.id }?.style.redactionStrength, .light)
        XCTAssertEqual(canvas.annotations.first { $0.id == b.id }?.style.redactionStrength, .medium)
    }
}
