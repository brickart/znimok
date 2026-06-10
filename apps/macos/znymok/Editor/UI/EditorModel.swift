import AppKit
import SwiftUI

/// Drives the Temporary Editor's SwiftUI views and holds the live shell wiring. In Slice 1 the
/// annotation engine doesn't exist yet, so the model carries the captured image, the (purely visual)
/// selected tool, a transient export-confirmation toast, and the export actions. Slice 2 grows the
/// annotation collection, selection, and Edit History onto this same object.
@MainActor
final class EditorModel: ObservableObject {
    /// The MVP Toolset tabs in the header. Selection is real (it drives the accent wash) but does not
    /// yet change canvas behavior — the tools become live from Slice 2 onward.
    enum Tool: CaseIterable {
        case select, arrow, rectangle, text
    }

    let captured: CapturedImage

    @Published var selectedTool: Tool = .select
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

    /// Copy Image: always copies the full flattened result, regardless of the (future) selection, and
    /// leaves the editor open with a subtle confirmation.
    func copyImage() {
        export.copyToPasteboard(EditorFlatten.flatten(captured))
        flash("Copied")
    }

    /// Save PNG: native Save panel with a timestamped default name; flashes success only on a real
    /// write, leaving the editor open either way.
    func savePNG() {
        let suggestedName = ExportFilename.png(for: Date())
        export.savePNG(EditorFlatten.flatten(captured), suggestedName: suggestedName) { [weak self] saved in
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
