import AppKit
import Combine

/// Bridges AppShell.activeEditor (pure-logic Combine stream) to an EditorWindowController (AppKit).
///
/// Observes the shell's published session on the main queue and opens / closes the single
/// Temporary Editor window in response. Owned by AppComponents for the app's lifetime.
final class LiveEditorHost {
    private var windowController: EditorWindowController?
    private var cancellable: AnyCancellable?

    /// Subscribe to the shell's editor session stream. Call once from AppComponents.init.
    @MainActor
    func attach(to shell: AppShell) {
        cancellable = shell.$activeEditor
            .receive(on: DispatchQueue.main)
            .sink { [weak self] session in
                guard let self else { return }
                if let session {
                    self.openEditor(session: session)
                } else {
                    self.closeEditor()
                }
            }
    }

    @MainActor
    private func openEditor(session: EditorSession) {
        // Enforce single-editor constraint: close any existing window first.
        closeEditor()
        let wc = EditorWindowController(session: session)
        wc.centerOnActiveDisplay()
        wc.showWindow(nil)
        windowController = wc
    }

    @MainActor
    private func closeEditor() {
        windowController?.close()
        windowController = nil
    }
}
