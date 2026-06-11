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
    /// Basic Zoom: the pure viewport (scale + pan) the canvas renders through. Always opens at fit;
    /// never persisted across captures — a fresh model means a fresh viewport.
    @Published private(set) var viewport: CanvasViewport
    /// A brief "Copied" / "Saved" confirmation; `nil` hides it. Export leaves the window open with
    /// this subtle feedback (CONTEXT.md "MVP Export").
    @Published var toast: String?

    private let export: EditorExportService

    /// Wired by the window controller to the real window's traffic-light actions.
    var onClose: () -> Void = {}
    var onMiniaturize: () -> Void = {}
    var onZoom: () -> Void = {}

    /// Checkerboard breathing room around the image at fit and at the pan limits.
    private static let canvasInset: CGFloat = 24

    init(captured: CapturedImage, export: EditorExportService) {
        self.captured = captured
        self.export = export
        self.viewport = CanvasViewport.opening(
            imagePixelSize: CGSize(width: CGFloat(captured.cgImage.width),
                                   height: CGFloat(captured.cgImage.height)),
            displayScale: captured.metrics.scale,
            canvasSize: .zero,
            inset: Self.canvasInset)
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

    // MARK: - Basic Zoom

    /// The header's live zoom readout, e.g. "90%".
    var zoomLabel: String { "\(Int(viewport.zoomPercent.rounded()))%" }
    var canZoomIn: Bool { viewport.scale < viewport.maxScale - 0.0001 }
    var canZoomOut: Bool { viewport.scale > viewport.fitScale + 0.0001 }

    func zoomIn() { viewport.zoomIn() }
    func zoomOut() { viewport.zoomOut() }
    func zoomToFit() { viewport.zoomToFit() }
    func zoomToActualSize() { viewport.zoomToActualSize() }
    func magnify(by factor: CGFloat, anchor: CGPoint) { viewport.magnify(by: factor, anchor: anchor) }
    func scroll(by delta: CGSize) { viewport.scroll(by: delta) }

    /// The canvas reports its size on appear and on every layout change.
    func canvasResized(to size: CGSize) {
        guard size != viewport.canvasSize else { return }
        viewport.canvasResized(to: size)
    }

    // MARK: - Manual Redaction preview

    /// The original screenshot decoded once for `RedactionEffect` sampling — the base image never
    /// changes (ADR 0008), so every redaction preview shares this one source and can never pick up
    /// annotation pixels.
    private lazy var redactionSource = RedactionEffect.Source(image: captured.cgImage)
    private lazy var redactionCellSize = RedactionEffect.cellSize(
        for: RedactionEffect.defaultStrength, displayScale: captured.metrics.scale)
    /// Rendered patches keyed by annotation, reused until the redaction's rect changes — drag frames
    /// recompute, while idle redraws (pan, zoom, selection) hit the cache.
    private var redactionPatches: [Annotation.ID: (rect: CGRect, drawn: CGRect, patch: CGImage)] = [:]

    /// The pixelated patch the canvas draws for a redaction — the live effect during the drag and the
    /// committed look after, both rendered by the same pure math as the export flatten. Returns the
    /// image-space rect actually covered (the redaction clamped to the screenshot) plus its bitmap,
    /// or `nil` when the redaction lies wholly outside the image.
    func redactionPatch(for annotation: Annotation) -> (rect: CGRect, image: CGImage)? {
        guard case .redaction(let rect) = annotation.shape else { return nil }
        if let cached = redactionPatches[annotation.id], cached.rect == rect {
            return (cached.drawn, cached.patch)
        }
        guard let rendered = redactionSource?.patch(for: rect, cellSize: redactionCellSize) else {
            return nil
        }
        redactionPatches[annotation.id] = (rect, rendered.rect, rendered.image)
        return rendered
    }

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
