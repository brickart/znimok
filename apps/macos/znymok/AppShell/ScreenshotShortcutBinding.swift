import Combine
import Foundation

/// Registers the configured screenshot shortcut with the native global-hotkey layer.
///
/// The concrete macOS implementation lives in `CarbonScreenshotShortcutRegistrar`; this protocol keeps
/// shortcut binding testable without installing a real system hotkey in XCTest.
@MainActor
protocol ScreenshotShortcutRegistering: AnyObject {
    func register(_ shortcut: ScreenshotShortcut, action: @escaping @MainActor () -> Void)
    func unregister()
}

/// Keeps the live global screenshot shortcut in sync with Preferences.
@MainActor
final class ScreenshotShortcutBinding {
    private let registrar: ScreenshotShortcutRegistering
    private let action: @MainActor () -> Void
    private var cancellable: AnyCancellable?

    init(
        model: PreferencesModel,
        registrar: ScreenshotShortcutRegistering,
        action: @escaping @MainActor () -> Void
    ) {
        self.registrar = registrar
        self.action = action

        apply(model.screenshotShortcut)
        cancellable = model.$screenshotShortcut
            .dropFirst()
            .sink { [weak self] shortcut in
                self?.apply(shortcut)
            }
    }

    private func apply(_ shortcut: ScreenshotShortcut) {
        guard shortcut.isValid else {
            registrar.unregister()
            return
        }
        registrar.register(shortcut, action: action)
    }
}
