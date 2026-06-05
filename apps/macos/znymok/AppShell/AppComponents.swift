import Foundation

/// App-level coordinator: owns the AppShell and LiveEditorHost and wires them together.
///
/// Used as the single @StateObject in ZnymokApp, which avoids the SwiftUI init-order
/// trap that arises when two inter-dependent @StateObjects are initialised separately.
@MainActor
final class AppComponents: ObservableObject {
    let shell: AppShell
    private let editorHost = LiveEditorHost()
    private let shortcutBinding: ScreenshotShortcutBinding

    init() {
        let preferencesModel = PreferencesModel(store: UserDefaultsShortcutStore())
        let checker = LivePermissionChecker()
        let capture = LiveCaptureStarter()
        let shell = AppShell(
            capture: capture,
            preferences: LivePreferencesOpener(model: preferencesModel),
            termination: LiveAppTerminator(),
            permissions: checker,
            permissionSetup: LivePermissionSetupPresenter(checker: checker)
        )
        capture.onCaptureSuccess = { [weak shell] session in
            shell?.presentEditor(session)
        }

        self.shell = shell
        shortcutBinding = ScreenshotShortcutBinding(
            model: preferencesModel,
            registrar: CarbonScreenshotShortcutRegistrar()
        ) { [weak shell] in
            shell?.takeScreenshot()
        }
        editorHost.attach(to: shell)
    }
}
