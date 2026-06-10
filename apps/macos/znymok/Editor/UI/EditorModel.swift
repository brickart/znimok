import AppKit
import SwiftUI

/// Drives the Temporary Editor's SwiftUI views and bridges them to the pure `EditorState` engine
/// (ADR 0007) and the live export shell. The views read `editor` for the tool, annotations, and
/// selection, and call these thin methods to mutate it; every mutation flows through the engine so
/// Edit History and Stacking Order stay in one place. The captured image, a transient
/// export-confirmation toast, and Copy/Save round out the shell wiring.
@MainActor
final class EditorModel: ObservableObject {
    let captured: CapturedImage

    /// The annotation engine: active tool, ordered annotations, selection, and Edit History. Mutating
    /// it through these methods republishes the views.
    @Published var editor = EditorState()
    /// A brief "Copied" / "Saved" confirmation; `nil` hides it. Export leaves the window open with
    /// this subtle feedback (CONTEXT.md "MVP Export").
    @Published var toast: String?

    private let export: EditorExportService

    /// Wired by the window controller to the real window's traffic-light actions.
    var onClose: () -> Void = {}
    var onMiniaturize: () -> Void = {}
    var onZoom: () -> Void = {}

    init(captured: CapturedImage, export: EditorExportService) {
        self.captured = captured
        self.export = export
    }

    // MARK: - Engine intents

    func selectTool(_ tool: EditorState.Tool) { editor.selectTool(tool) }
    func pointerDown(at point: CGPoint, handleRadius: CGFloat) {
        editor.pointerDown(at: point, handleRadius: handleRadius)
    }
    func pointerDrag(to point: CGPoint, shiftConstrained: Bool) {
        editor.pointerDrag(to: point, shiftConstrained: shiftConstrained)
    }
    func pointerUp(at point: CGPoint, shiftConstrained: Bool) {
        editor.pointerUp(at: point, shiftConstrained: shiftConstrained)
    }
    func deleteSelection() { editor.deleteSelection() }
    func undo() { editor.undo() }
    func redo() { editor.redo() }

    // MARK: - Text editing

    var isEditingText: Bool { editor.isEditingText }
    func updateEditingText(_ string: String, box: CGRect) { editor.updateEditingText(string, box: box) }
    func commitTextEditing() { editor.commitTextEditing() }
    func beginEditingText(_ id: Annotation.ID) { editor.beginEditingText(id) }

    /// Run the Editor Escape Behavior; the window controller closes the editor only on `nothingActive`.
    @discardableResult
    func escape() -> EditorState.EscapeOutcome { editor.escape() }

    // MARK: - Export

    /// Copy Image: always copies the full flattened result — image plus annotations — regardless of
    /// the selection, and leaves the editor open with a subtle confirmation.
    func copyImage() {
        export.copyToPasteboard(EditorFlatten.flatten(captured, annotations: editor.annotations))
        flash("Copied")
    }

    /// Save PNG: native Save panel with a timestamped default name; flashes success only on a real
    /// write, leaving the editor open either way.
    func savePNG() {
        let suggestedName = ExportFilename.png(for: Date())
        let image = EditorFlatten.flatten(captured, annotations: editor.annotations)
        export.savePNG(image, suggestedName: suggestedName) { [weak self] saved in
            guard saved else { return }
            self?.flash("Saved")
        }
    }

    private func flash(_ message: String) {
        withAnimation { toast = message }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            withAnimation { self?.toast = nil }
        }
    }
}
