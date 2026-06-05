import XCTest
@testable import Znymok

@MainActor
final class ScreenshotShortcutBindingTests: XCTestCase {
    private final class StoreStub: ShortcutStoring {
        var stored: ScreenshotShortcut?
        init(stored: ScreenshotShortcut? = nil) {
            self.stored = stored
        }
        func load() -> ScreenshotShortcut? { stored }
        func save(_ shortcut: ScreenshotShortcut) { stored = shortcut }
    }

    private final class RegistrarSpy: ScreenshotShortcutRegistering {
        private(set) var registeredShortcuts: [ScreenshotShortcut] = []
        private(set) var unregisterCount = 0
        private var action: (@MainActor () -> Void)?

        func register(_ shortcut: ScreenshotShortcut, action: @escaping @MainActor () -> Void) {
            registeredShortcuts.append(shortcut)
            self.action = action
        }

        func unregister() {
            unregisterCount += 1
        }

        func fire() {
            action?()
        }
    }

    func test_init_registersCurrentPreferenceShortcut() {
        let model = PreferencesModel(store: StoreStub())
        let registrar = RegistrarSpy()
        _ = ScreenshotShortcutBinding(model: model, registrar: registrar) {}
        XCTAssertEqual(registrar.registeredShortcuts, [.developmentDefault])
    }

    func test_preferenceChangeReregistersShortcut() {
        let model = PreferencesModel(store: StoreStub())
        let registrar = RegistrarSpy()
        let binding = ScreenshotShortcutBinding(model: model, registrar: registrar) {}

        let replacement = ScreenshotShortcut(keyCode: 15, character: "r", modifiers: [.command, .option])
        model.updateShortcut(replacement)

        XCTAssertNotNil(binding)
        XCTAssertEqual(registrar.registeredShortcuts, [.developmentDefault, replacement])
    }

    func test_registeredActionInvokesCaptureRequest() {
        let model = PreferencesModel(store: StoreStub())
        let registrar = RegistrarSpy()
        var captureRequestCount = 0
        _ = ScreenshotShortcutBinding(model: model, registrar: registrar) {
            captureRequestCount += 1
        }

        registrar.fire()

        XCTAssertEqual(captureRequestCount, 1)
    }
}
