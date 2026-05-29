import XCTest
import AppKit
@testable import Znymok

@MainActor
final class EditorWindowControllerTests: XCTestCase {

    // MARK: Window constraints

    func test_minimumWindowWidth_isAtLeast720() throws {
        let wc = EditorWindowController(session: EditorSession())
        XCTAssertGreaterThanOrEqual(
            try XCTUnwrap(wc.window).minSize.width, 720,
            "Editor must be at least 720 pt wide"
        )
    }

    func test_minimumWindowHeight_isAtLeast480() throws {
        let wc = EditorWindowController(session: EditorSession())
        XCTAssertGreaterThanOrEqual(
            try XCTUnwrap(wc.window).minSize.height, 480,
            "Editor must be at least 480 pt tall"
        )
    }

    func test_window_isResizable() throws {
        let wc = EditorWindowController(session: EditorSession())
        XCTAssertTrue(
            try XCTUnwrap(wc.window).styleMask.contains(.resizable),
            "Editor must be user-resizable"
        )
    }

    func test_window_isClosable() throws {
        let wc = EditorWindowController(session: EditorSession())
        XCTAssertTrue(
            try XCTUnwrap(wc.window).styleMask.contains(.closable),
            "Editor must be closable"
        )
    }

    // MARK: Close without prompt (PRD decision #30)

    func test_windowShouldClose_returnsTrueWithoutPrompt() {
        let wc = EditorWindowController(session: EditorSession())
        let window = wc.window!
        XCTAssertTrue(
            wc.windowShouldClose(window),
            "Editor must close immediately — no unsaved-changes prompt"
        )
    }

    // MARK: Default session size

    func test_defaultSession_producesAtLeastMinimumWindowSize() throws {
        let wc = EditorWindowController(session: EditorSession())
        let window = try XCTUnwrap(wc.window)
        XCTAssertGreaterThanOrEqual(window.frame.width,  EditorWindowController.minimumSize.width)
        XCTAssertGreaterThanOrEqual(window.frame.height, EditorWindowController.minimumSize.height)
    }

    // MARK: Session with image

    func test_smallImageSession_usesMinimumWindowSize() throws {
        let image = NSImage(size: NSSize(width: 100, height: 80))
        let session = EditorSession(image: image)
        let wc = EditorWindowController(session: session)
        let window = try XCTUnwrap(wc.window)
        XCTAssertGreaterThanOrEqual(window.frame.width,  EditorWindowController.minimumSize.width)
        XCTAssertGreaterThanOrEqual(window.frame.height, EditorWindowController.minimumSize.height)
    }

    // MARK: EditorSession

    func test_defaultEditorSession_hasNoImage() {
        XCTAssertNil(EditorSession().image)
    }

    func test_editorSession_storesImage() {
        let img = NSImage(size: NSSize(width: 200, height: 150))
        XCTAssertNotNil(EditorSession(image: img).image)
    }

    func test_editorSession_equalityByIdOnly() {
        let id = UUID()
        let img = NSImage(size: NSSize(width: 10, height: 10))
        let a = EditorSession(id: id, image: nil)
        let b = EditorSession(id: id, image: img)
        XCTAssertEqual(a, b, "Two sessions with the same id must be equal regardless of image")
    }

    func test_editorSession_differentIds_areNotEqual() {
        XCTAssertNotEqual(EditorSession(), EditorSession())
    }
}
