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

    func selectTool(_ tool: EditorState.Tool) {
        editor.selectTool(tool)
        // Start the preview build the moment the tool is picked — the select→drag gap dwarfs the
        // build, so the live effect is ready before the first drag frame needs it.
        if tool == .redaction { prepareRedactionPreview() }
    }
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

    /// Color Swatches pick from the Contextual Modifiers slot — recolors the selected object
    /// and/or updates the tool's Session Style Default (last-used wins, in the engine).
    func setStrokeColor(_ color: RGBAColor) { editor.setStrokeColor(color) }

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

    /// The whole screenshot pixelated once (the base image never changes, ADR 0008), built off the
    /// main thread when the Blur tool is first selected. Every patch the canvas draws — including
    /// each live drag frame — is an O(1) crop of the `ready` image, which is what keeps a
    /// screen-sized redaction smooth on a Retina capture.
    enum RedactionPreview {
        case idle
        case building
        case ready(RedactionEffect.Pixelated)
        /// The screenshot couldn't be decoded — the canvas falls back to the solid privacy fill,
        /// unlike `building`, which is a sub-second wait the canvas marks with a dashed outline.
        case failed
    }

    @Published private(set) var redactionPreview: RedactionPreview = .idle
    /// Retained for the styling slices: a strength change rebuilds the pixelation from this decode
    /// instead of paying the full-image decode again.
    private var redactionSource: RedactionEffect.Source?

    var redactionPreviewFailed: Bool {
        if case .failed = redactionPreview { return true }
        return false
    }

    /// The built preview, handed to export so Copy/Save crop the exact bitmap the canvas drew.
    private var readyRedactionPreview: RedactionEffect.Pixelated? {
        if case .ready(let pixelated) = redactionPreview { return pixelated }
        return nil
    }

    /// The pixelated patch the canvas draws for a redaction — the live effect during the drag and the
    /// committed look after, cropped from the same precomputed image the export flatten reuses.
    /// Returns the image-space rect actually covered (the redaction clamped to the screenshot) plus
    /// its bitmap, or `nil` when the redaction lies wholly outside the image or the preview isn't
    /// ready yet (the canvas then draws the state-appropriate fallback).
    func redactionPatch(for annotation: Annotation) -> (rect: CGRect, image: CGImage)? {
        guard case .redaction(let rect) = annotation.shape else { return nil }
        switch redactionPreview {
        case .ready(let pixelated):
            return pixelated.patch(for: rect)
        case .idle:
            // A redaction reached the canvas without the tool ever being selected (redo, programmatic
            // state) — kick the build now, deferred a tick because this is called mid-render.
            Task { @MainActor [weak self] in self?.prepareRedactionPreview() }
            return nil
        case .building, .failed:
            return nil
        }
    }

    private func prepareRedactionPreview() {
        guard case .idle = redactionPreview else { return }
        redactionPreview = .building
        let image = captured.cgImage
        let cellSize = RedactionEffect.cellSize(for: RedactionEffect.defaultStrength,
                                                displayScale: captured.metrics.scale)
        Task.detached(priority: .userInitiated) { [weak self] in
            let source = RedactionEffect.Source(image: image)
            let pixelated = source?.pixelated(cellSize: cellSize)
            await self?.finishRedactionPreview(source: source, pixelated: pixelated)
        }
    }

    private func finishRedactionPreview(source: RedactionEffect.Source?,
                                        pixelated: RedactionEffect.Pixelated?) {
        redactionSource = source
        redactionPreview = pixelated.map(RedactionPreview.ready) ?? .failed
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
        export.copyToPasteboard(EditorFlatten.flatten(captured, annotations: editor.annotations,
                                                      redactions: readyRedactionPreview))
        flash("Copied")
    }

    /// Save PNG: native Save panel with a timestamped default name; flashes success only on a real
    /// write, leaving the editor open either way.
    func savePNG() {
        let suggestedName = ExportFilename.png(for: Date())
        let image = EditorFlatten.flatten(captured, annotations: editor.annotations,
                                          redactions: readyRedactionPreview)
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
