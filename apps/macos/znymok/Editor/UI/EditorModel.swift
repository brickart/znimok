import AppKit
import Combine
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

    /// The single rough-or-crisp input both renderers take (ADR 0012): the canvas preview, the inline
    /// text field and the export flatten read this one value — for the strokes and the text face
    /// alike — so they can never disagree. Follows the **Clean Style** preference live, so flipping
    /// the Settings toggle restyles an open editor at once.
    @Published private(set) var rendering: RoughStroke.Rendering = .rough

    /// Wired by the window controller to the real window's traffic-light actions.
    var onClose: () -> Void = {}
    var onMiniaturize: () -> Void = {}
    var onZoom: () -> Void = {}

    /// Checkerboard breathing room around the image at fit and at the pan limits.
    private static let canvasInset: CGFloat = 24

    /// `rendering` must publish the current rendering on subscription and every change after it —
    /// the coordinator wires it to the **Clean Style** preference.
    init(captured: CapturedImage, export: EditorExportService,
         rendering: AnyPublisher<RoughStroke.Rendering, Never>) {
        self.captured = captured
        self.export = export
        let pixelSize = CGSize(width: CGFloat(captured.cgImage.width),
                               height: CGFloat(captured.cgImage.height))
        self.editor = EditorState(imageSize: pixelSize)
        self.viewport = CanvasViewport.opening(
            imagePixelSize: pixelSize,
            displayScale: captured.metrics.scale,
            canvasSize: .zero,
            inset: Self.canvasInset)
        // Follow the preference for as long as this editor lives (the subscription ends with
        // `self`); the current value arrives synchronously, before the first draw.
        rendering
            .removeDuplicates()
            .assign(to: &$rendering)
    }

    // MARK: - Engine intents

    func selectTool(_ tool: EditorState.Tool) {
        editor.selectTool(tool)
        // Entering Crop reveals the full image, switching away re-fits to the (possibly new) crop —
        // both are content-bounds changes, so re-fit the viewport off the engine's content bounds.
        syncViewportContent()
        // Start the preview build the moment the tool is picked — the select→drag gap dwarfs the
        // build, so the live effect is ready before the first drag frame needs it. The variant is
        // the tool's session default: whatever the next redaction will actually use.
        if tool == .redaction {
            prepareRedactionPreview(for: editor.styleDefaults.style(for: .redaction).redactionVariant)
        }
    }

    // MARK: - Crop (ADR 0010)

    /// Commit the in-progress Crop frame (Enter). Committing re-fits the viewport off the new content
    /// bounds — but only when the Crop tool stays active does the canvas still show the full image.
    func commitCrop() {
        editor.commitCrop()
        syncViewportContent()
    }

    /// Snap the in-progress Crop frame back to the full image (the header's Reset).
    func resetCrop() { editor.resetCrop() }

    /// The Crop modifier slot's live `W × H px` readout, or `nil` when the Crop tool is inactive.
    var cropSizeText: String? {
        guard let frame = editor.cropFrame else { return nil }
        return "\(Int(frame.width.rounded())) × \(Int(frame.height.rounded())) px"
    }

    /// Re-fit the viewport to the engine's current content bounds (a no-op when unchanged, so live
    /// zoom/pan survive). Called whenever a tool switch, crop commit, or undo/redo moves the bounds.
    private func syncViewportContent() {
        viewport.setContent(editor.contentBounds)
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
    // Undo/redo can re-expand or re-crop the image, so re-fit the viewport off the restored bounds.
    func undo() { editor.undo(); syncViewportContent() }
    func redo() { editor.redo(); syncViewportContent() }

    /// Contextual Modifiers picks — each restyles the selected object and/or updates the tool's
    /// Session Style Default (last-used wins, in the engine).
    func setStrokeColor(_ color: RGBAColor) { editor.setStrokeColor(color) }
    func setStrokeWidth(_ width: CGFloat) { editor.setStrokeWidth(width) }
    func setFontSize(_ size: CGFloat) { editor.setFontSize(size) }
    func setFillColor(_ color: RGBAColor?) { editor.setFillColor(color) }
    func setMarkerSize(_ size: MarkerSize) { editor.setMarkerSize(size) }

    /// Mode/strength picks also prewarm the chosen variant's preview, so the canvas swaps from the
    /// old effect to the new one as soon as the off-main render lands.
    func setRedactionMode(_ mode: RedactionEffect.Mode) {
        editor.setRedactionMode(mode)
        prepareContextualRedactionPreview()
    }
    func setRedactionStrength(_ strength: RedactionEffect.Strength) {
        editor.setRedactionStrength(strength)
        prepareContextualRedactionPreview()
    }

    private func prepareContextualRedactionPreview() {
        guard editor.contextualTool == .redaction, let style = editor.contextualStyle else { return }
        prepareRedactionPreview(for: style.redactionVariant)
    }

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

    /// One whole-screenshot render per effect Variant in use (the base image never changes, ADR
    /// 0008), built off the main thread. Every patch the canvas draws — including each live drag
    /// frame — is an O(1) crop of a `ready` render, which is what keeps a screen-sized redaction
    /// smooth on a Retina capture.
    enum RedactionPreview {
        case building
        case ready(RedactionEffect.Rendered)
        /// The screenshot couldn't be decoded or rendered — the canvas falls back to the solid
        /// privacy fill, unlike `building`, which is a sub-second wait marked by a dashed outline.
        case failed
    }

    /// Keyed by effect Variant; a variant absent from the dictionary was never requested.
    @Published private(set) var redactionPreviews: [RedactionEffect.Variant: RedactionPreview] = [:]
    /// The one decode of the original screenshot, shared by every variant render so a mode or
    /// strength change pays only the effect pass, never the full-image decode again.
    private var redactionSource: RedactionEffect.Source?

    func redactionPreviewFailed(for annotation: Annotation) -> Bool {
        if case .failed = redactionPreviews[annotation.style.redactionVariant] { return true }
        return false
    }

    /// The built renders, handed to export so Copy/Save crop the exact bitmaps the canvas drew.
    private var readyRedactionPreviews: [RedactionEffect.Variant: RedactionEffect.Rendered] {
        redactionPreviews.compactMapValues {
            if case .ready(let rendered) = $0 { return rendered }
            return nil
        }
    }

    /// The effect patch the canvas draws for a redaction — the live effect during the drag and the
    /// committed look after, cropped from the same per-variant render the export flatten reuses.
    /// Returns the image-space rect actually covered (the redaction clamped to the screenshot) plus
    /// its bitmap, or `nil` when the redaction lies wholly outside the image or its variant isn't
    /// ready yet (the canvas then draws the state-appropriate fallback).
    func redactionPatch(for annotation: Annotation) -> (rect: CGRect, image: CGImage)? {
        guard case .redaction(let rect) = annotation.shape else { return nil }
        let variant = annotation.style.redactionVariant
        switch redactionPreviews[variant] {
        case .ready(let rendered):
            return rendered.patch(for: rect)
        case nil:
            // A redaction with this variant reached the canvas without it ever being requested
            // (undo/redo, restyle) — kick the build now, deferred a tick because this is called
            // mid-render.
            Task { @MainActor [weak self] in self?.prepareRedactionPreview(for: variant) }
            return nil
        case .building, .failed:
            return nil
        }
    }

    private func prepareRedactionPreview(for variant: RedactionEffect.Variant) {
        guard redactionPreviews[variant] == nil else { return }
        redactionPreviews[variant] = .building
        let image = captured.cgImage
        let displayScale = captured.metrics.scale
        let decoded = redactionSource
        Task.detached(priority: .userInitiated) { [weak self] in
            let source = decoded ?? RedactionEffect.Source(image: image)
            let rendered = source?.rendered(for: variant, displayScale: displayScale)
            await self?.finishRedactionPreview(for: variant, source: source, rendered: rendered)
        }
    }

    private func finishRedactionPreview(for variant: RedactionEffect.Variant,
                                        source: RedactionEffect.Source?,
                                        rendered: RedactionEffect.Rendered?) {
        redactionSource = source
        redactionPreviews[variant] = rendered.map(RedactionPreview.ready) ?? .failed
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
                                                      crop: editor.cropRect,
                                                      redactions: readyRedactionPreviews,
                                                      rendering: rendering))
        flash("Copied")
    }

    /// Save PNG: native Save panel with a timestamped default name; flashes success only on a real
    /// write, leaving the editor open either way.
    func savePNG() {
        let suggestedName = ExportFilename.png(for: Date())
        let image = EditorFlatten.flatten(captured, annotations: editor.annotations,
                                          crop: editor.cropRect,
                                          redactions: readyRedactionPreviews,
                                          rendering: rendering)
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
