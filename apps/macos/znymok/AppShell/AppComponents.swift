import Foundation

/// App-level coordinator: owns the AppShell and LiveEditorHost and wires them together.
///
/// Used as the single @StateObject in ZnymokApp, which avoids the SwiftUI init-order
/// trap that arises when two inter-dependent @StateObjects are initialised separately.
@MainActor
final class AppComponents: ObservableObject {
    let shell: AppShell
    private let editorHost = LiveEditorHost()

    init() {
        shell = makeLiveAppShell()
        editorHost.attach(to: shell)
    }
}
