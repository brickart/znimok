import AppKit
import SwiftUI

/// The editor canvas: the captured screenshot drawn through the `CanvasViewport` (Basic Zoom — the
/// live scale plus pan origin) on a subtle checkerboard Canvas Background (CONTEXT.md), with the
/// Editable Annotations and a selection overlay drawn on top and pointer events routed into the
/// `EditorState` engine. The viewport math is pure Core (ADR 0007), so on-screen drawing and
/// image-space hit-testing share one mapping at any zoom; the checkerboard and selection chrome are
/// editor-only and never reach the exported image (`EditorFlatten`).
struct EditorCanvasView: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        GeometryReader { geometry in
            let viewport = model.viewport
            // The content window (crop region, or the full image while cropping) the canvas shows and
            // clips to; the full image is drawn behind it, shifted so the content rect aligns to origin
            // (ADR 0010), so widening a crop frame reveals retained pixels.
            let content = viewport.contentSize
            let image = viewport.imageDrawSize
            let imageInWindow = CGPoint(x: viewport.imageOrigin.x - viewport.origin.x,
                                        y: viewport.imageOrigin.y - viewport.origin.y)
            ZStack(alignment: .topLeading) {
                CheckerboardBackground()
                ZStack(alignment: .topLeading) {
                    Image(decorative: model.captured.cgImage, scale: model.captured.metrics.scale)
                        .resizable()
                        // Nearest-neighbor past 100% so zooming in shows crisp device pixels, not blur.
                        .interpolation(viewport.zoomPercent > 100.5 ? .none : .high)
                        .frame(width: image.width, height: image.height)
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
                    AnnotationLayer(model: model, transform: viewport.transform)
                        .frame(width: image.width, height: image.height)
                }
                .frame(width: image.width, height: image.height, alignment: .topLeading)
                .offset(x: imageInWindow.x, y: imageInWindow.y)
                .frame(width: content.width, height: content.height, alignment: .topLeading)
                // Only the content region shows; under a crop the rest of the image is hidden.
                .clipped()
                .offset(x: viewport.origin.x, y: viewport.origin.y)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            // A panned image must not slide out from under the canvas (e.g. beneath the header).
            .clipped()
            .onAppear { model.canvasResized(to: geometry.size) }
            .onChange(of: geometry.size) { _, size in model.canvasResized(to: size) }
        }
    }
}

/// Draws the ordered annotations and the selection overlay in Stacking Order, and turns canvas-point
/// pointer gestures into image-space engine calls through the shared `CanvasTransform`. Its frame is
/// exactly the drawn image, so a local point maps to an image pixel by dividing out the scale.
private struct AnnotationLayer: View {
    @ObservedObject var model: EditorModel
    let transform: CanvasTransform

    /// On-screen grab radius (points) for a resize handle, and the drawn handle's side length.
    private let handleGrab: CGFloat = 8
    private let handleSize: CGFloat = 7

    @State private var isDragging = false
    /// True when the current gesture was consumed by committing an active text edit (click-away), so it
    /// must not also start a draw or place a new label.
    @State private var committedTextThisGesture = false
    /// The pointer's canvas-point location while hovering — drives the Number tool's ghost badge.
    @State private var hoverLocation: CGPoint?

    var body: some View {
        Canvas { context, size in
            // Each badge's digit is derived from creation order, so key off the unordered array.
            let numbers = Annotation.numberSequence(model.editor.annotations)
            // Render order, not creation order: the Redaction Band draws beneath everything (ADR 0008).
            for annotation in Annotation.renderOrder(model.editor.annotations) {
                draw(annotation, number: numbers[annotation.id], in: &context)
            }
            // The Crop tool draws its single dimmed frame instead of annotation selection chrome.
            if model.editor.tool == .crop {
                if let frame = model.editor.cropFrame {
                    drawCropFrame(frame, canvasSize: size, in: &context)
                }
            } else if let selected = model.editor.selectedAnnotation {
                drawSelection(of: selected, in: &context)
            }
            // Ghost preview (CONTEXT.md "Number Marker"): while the Number tool is active, preview the
            // next badge at the cursor so the user sees what a click will drop. Number-only — no other
            // tool previews.
            if model.editor.tool == .number, let hover = hoverLocation {
                drawNumberGhost(at: hover, nextNumber: numbers.count + 1, in: &context)
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let location): hoverLocation = location
            case .ended: hoverLocation = nil
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !isDragging {
                        isDragging = true
                        // Click-away: a press anywhere on the canvas while a label is focused commits it
                        // and goes no further, so the click never also drops a fresh box.
                        if model.isEditingText {
                            committedTextThisGesture = true
                            model.commitTextEditing()
                            return
                        }
                        model.pointerDown(at: imagePoint(value.startLocation),
                                          handleRadius: handleGrab / transform.scale)
                    }
                    guard !committedTextThisGesture else { return }
                    model.pointerDrag(to: imagePoint(value.location), shiftConstrained: Self.shiftHeld)
                }
                .onEnded { value in
                    defer { isDragging = false; committedTextThisGesture = false }
                    guard !committedTextThisGesture else { return }
                    model.pointerUp(at: imagePoint(value.location), shiftConstrained: Self.shiftHeld)
                }
        )
        .simultaneousGesture(
            SpatialTapGesture(count: 2)
                .onEnded { value in reEditText(under: value.location) }
        )
        .overlay(alignment: .topLeading) { inlineTextEditor }
    }

    /// Double-clicking a committed Text label with Select/Move re-opens it for editing (Text remains
    /// editable). Other tools and non-text targets are left alone.
    private func reEditText(under location: CGPoint) {
        guard model.editor.tool == .select else { return }
        let point = imagePoint(location)
        guard let id = AnnotationHitTesting.topmost(in: model.editor.annotations, at: point,
                                                    tolerance: handleGrab / transform.scale),
              case .text = model.editor.annotations.first(where: { $0.id == id })?.shape else { return }
        model.beginEditingText(id)
    }

    /// The on-canvas text field shown while a label is focused, positioned at its box at the fit-scale.
    @ViewBuilder private var inlineTextEditor: some View {
        if let id = model.editor.editingText,
           let annotation = model.editor.annotations.first(where: { $0.id == id }),
           case .text(let box, let string) = annotation.shape {
            let origin = transform.canvasPoint(fromImagePixel: box.origin)
            InlineTextEditor(
                text: string,
                pointSize: annotation.style.fontSize * transform.scale,
                color: annotation.style.strokeColor.color,
                onChange: { newString, fittedPointSize in
                    let imageSize = CGSize(width: fittedPointSize.width / transform.scale,
                                           height: fittedPointSize.height / transform.scale)
                    model.updateEditingText(newString, box: CGRect(origin: box.origin, size: imageSize))
                })
                .offset(x: origin.x, y: origin.y)
                .id(id)
        }
    }

    /// The live Shift state read at gesture time — SwiftUI's `DragGesture` carries no modifier flags,
    /// so the shell asks AppKit, keeping the engine's Shift Constraints a pure value-level concern.
    private static var shiftHeld: Bool { NSEvent.modifierFlags.contains(.shift) }

    private func imagePoint(_ canvasPoint: CGPoint) -> CGPoint {
        transform.imagePixel(fromCanvasPoint: canvasPoint)
    }

    private func draw(_ annotation: Annotation, number: Int?, in context: inout GraphicsContext) {
        let color = annotation.style.strokeColor.color
        let lineWidth = annotation.style.strokeWidth * transform.scale
        // Shapes that render through the rough-stroke generator (ADR 0012) draw the same Core value
        // the export flattens: generated in image pixels at the capture's display scale, and only
        // *scaled* here through the canvas transform — never generated at canvas scale.
        if let geometry = RoughStroke.geometry(for: annotation,
                                               displayScale: model.captured.metrics.scale,
                                               rendering: model.strokeRendering) {
            draw(geometry, style: annotation.style, in: &context)
            return
        }
        switch annotation.shape {
        case .rectangle(let rect):
            // Rectangle Fill first, stroke on top — mirroring the flatten order so the canvas
            // preview matches the export.
            if let fill = annotation.style.fillColor {
                context.fill(Path(canvasRect(rect)), with: .color(fill.color))
            }
            context.stroke(Path(canvasRect(rect)), with: .color(color), lineWidth: lineWidth)
        case .ellipse(let rect):
            // Fill first, stroke on top — mirroring the rectangle and the flatten order.
            let path = Path(ellipseIn: canvasRect(rect))
            if let fill = annotation.style.fillColor {
                context.fill(path, with: .color(fill.color))
            }
            context.stroke(path, with: .color(color), lineWidth: lineWidth)
        case .arrow(let start, let end):
            context.stroke(arrowPath(from: start, to: end, strokeWidth: annotation.style.strokeWidth),
                           with: .color(color),
                           style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        case .line:
            // A Line never reaches here — it draws from its `RoughStroke.Geometry` above, rough or
            // crisp (the crisp value is the ideal headless segment, round-capped).
            break
        case .text(let box, let string):
            // While a label is being edited its live `NSTextField` is shown on top, so skip the static
            // draw for that one to avoid a doubled glyph.
            guard model.editor.editingText != annotation.id else { return }
            let origin = transform.canvasPoint(fromImagePixel: box.origin)
            let resolved = context.resolve(
                Text(string)
                    .font(.system(size: annotation.style.fontSize * transform.scale, weight: .semibold))
                    .foregroundColor(color))
            context.draw(resolved, at: origin, anchor: .topLeading)
        case .number(let center):
            // A filled badge with the derived digit centered in an auto-contrast color — the same look
            // the export flattens. No stroke (CONTEXT.md "Number Marker").
            drawNumberBadge(center: center, style: annotation.style, digit: number ?? 1,
                            opacity: 1, in: &context)
        case .redaction:
            // The live effect, during the drag and after: a crop of the model's precomputed
            // pixelation (the same bitmap the export reuses), drawn at the canvas scale. `.none`
            // interpolation keeps the cells crisp at any zoom.
            if let (rect, patch) = model.redactionPatch(for: annotation) {
                context.draw(Image(decorative: patch, scale: 1).interpolation(.none),
                             in: canvasRect(rect))
            } else if let fallback = annotation.shape.boundingRect
                .intersection(CGRect(origin: .zero, size: transform.imagePixelSize))
                .nonEmpty {
                if model.redactionPreviewFailed(for: annotation) {
                    // Privacy fail-safe, mirroring the export: never show readable content as
                    // "hidden" when the screenshot can't be decoded.
                    context.fill(Path(canvasRect(fallback)), with: .color(.black))
                } else {
                    // The preview is still building (it starts on tool selection, so only an
                    // instant drag lands here): mark the pending region with the selection-style
                    // dashed outline and let the effect pop in when the build publishes.
                    context.stroke(Path(canvasRect(fallback)),
                                   with: .color(.editorAccent.opacity(0.9)),
                                   style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
        }
    }

    /// Paint a `RoughStroke.Geometry` in canvas points: the closed fill outline first (when the style
    /// has a fill), then every stroke subpath on top, each stroked separately with round caps and
    /// round joins — mirroring the export (`EditorFlatten`) so canvas and Copy/Save match.
    private func draw(_ geometry: RoughStroke.Geometry, style: Annotation.Style,
                      in context: inout GraphicsContext) {
        if let outline = geometry.fill, let fill = style.fillColor {
            var path = canvasPath(outline)
            path.closeSubpath()
            context.fill(path, with: .color(fill.color))
        }
        let stroke = StrokeStyle(lineWidth: style.strokeWidth * transform.scale,
                                 lineCap: .round, lineJoin: .round)
        for subpath in geometry.strokes {
            context.stroke(canvasPath(subpath), with: .color(style.strokeColor.color), style: stroke)
        }
    }

    /// An image-pixel subpath mapped point by point through the canvas transform.
    private func canvasPath(_ subpath: RoughStroke.Subpath) -> Path {
        var path = Path()
        for segment in subpath {
            switch segment {
            case .move(let to):
                path.move(to: transform.canvasPoint(fromImagePixel: to))
            case .line(let to):
                path.addLine(to: transform.canvasPoint(fromImagePixel: to))
            case .cubic(let control1, let control2, let to):
                path.addCurve(to: transform.canvasPoint(fromImagePixel: to),
                              control1: transform.canvasPoint(fromImagePixel: control1),
                              control2: transform.canvasPoint(fromImagePixel: control2))
            }
        }
        return path
    }

    /// The shaft plus open "V" head of an arrow, in canvas points. Head size scales with the stroke so
    /// it reads at any zoom, mirroring the export path (`EditorFlatten`).
    private func arrowPath(from start: CGPoint, to end: CGPoint, strokeWidth: CGFloat) -> Path {
        let a = transform.canvasPoint(fromImagePixel: start)
        let b = transform.canvasPoint(fromImagePixel: end)
        let head = AnnotationGeometry.arrowheadMetrics(strokeWidth: strokeWidth * transform.scale)
        let (left, right) = AnnotationGeometry.arrowheadWings(from: a, to: b,
                                                              length: head.length, width: head.width)
        var path = Path()
        path.move(to: a); path.addLine(to: b)
        path.move(to: left); path.addLine(to: b); path.addLine(to: right)
        return path
    }

    /// Draw a Number Marker badge in canvas points: a filled circle in the style's primary color with
    /// the derived digit centered in an auto-contrast color, no stroke. `opacity` dims it for the ghost
    /// preview. Mirrors the export (`EditorFlatten.drawNumberBadge`) so canvas and Copy/Save match.
    private func drawNumberBadge(center: CGPoint, style: Annotation.Style, digit: Int,
                                 opacity: CGFloat, in context: inout GraphicsContext) {
        let diameter = style.markerSize.diameter * transform.scale
        let fill = style.fillColor ?? style.strokeColor
        let canvasCenter = transform.canvasPoint(fromImagePixel: center)
        let box = CGRect(x: canvasCenter.x - diameter / 2, y: canvasCenter.y - diameter / 2,
                         width: diameter, height: diameter)
        context.fill(Path(ellipseIn: box), with: .color(fill.color.opacity(opacity)))

        let resolved = context.resolve(
            Text(String(digit))
                .font(.system(size: diameter * 0.58, weight: .semibold))
                .foregroundColor(fill.contrastingDigit.color.opacity(opacity)))
        context.draw(resolved, at: canvasCenter, anchor: .center)
    }

    /// The Number tool's ghost badge at the cursor, in the tool's current Session Style Default and
    /// dimmed so it reads as a preview, not a placed marker.
    private func drawNumberGhost(at canvasPoint: CGPoint, nextNumber: Int,
                                 in context: inout GraphicsContext) {
        let style = model.editor.styleDefaults.style(for: .number)
        let center = transform.imagePixel(fromCanvasPoint: canvasPoint)
        drawNumberBadge(center: center, style: style, digit: nextNumber, opacity: 0.55, in: &context)
    }

    /// The Crop tool's single re-openable frame (ADR 0010): the image dimmed ~20% outside the frame
    /// (the Capture Overlay treatment), a thin border, and the eight resize handles. The interior is
    /// draggable; the whole frame is committed by Enter and reverted by Escape.
    private func drawCropFrame(_ frame: CGRect, canvasSize: CGSize, in context: inout GraphicsContext) {
        let frameRect = canvasRect(frame)
        var dimmed = Path(CGRect(origin: .zero, size: canvasSize))
        dimmed.addRect(frameRect)
        context.fill(dimmed, with: .color(.black.opacity(0.2)), style: FillStyle(eoFill: true))
        context.stroke(Path(frameRect), with: .color(.white.opacity(0.95)), lineWidth: 1)
        for handle in ResizeHandle.allCases {
            drawHandle(at: handle.position(in: frame), in: &context)
        }
    }

    private func drawSelection(of annotation: Annotation, in context: inout GraphicsContext) {
        switch annotation.shape {
        case .rectangle, .redaction, .ellipse:
            // Ellipse selects/resizes by its bounding box exactly like a rectangle (CONTEXT.md).
            let rect = canvasRect(annotation.shape.boundingRect)
            // A faint accent outline plus solid corner/edge handles — the Preview/Finder selection feel.
            context.stroke(Path(rect),
                           with: .color(.editorAccent.opacity(0.9)),
                           style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            for handle in ResizeHandle.allCases {
                drawHandle(at: handle.position(in: annotation.shape.boundingRect), in: &context)
            }
        case .arrow(let start, let end), .line(let start, let end):
            // No bounding outline for a one-dimensional shape — just the two endpoint handles, drawn
            // over the shaft.
            drawHandle(at: start, in: &context)
            drawHandle(at: end, in: &context)
        case .text:
            // A faint dashed box marks the label's drag bounds — no resize handles (text has none).
            context.stroke(Path(canvasRect(annotation.shape.boundingRect)),
                           with: .color(.editorAccent.opacity(0.9)),
                           style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        case .number:
            // A faint accent ring just outside the badge marks it selected — no handles (a badge has
            // no resize or drag-to-size). The box folds in the diameter from `Style`, so use the
            // annotation-level bounding rect.
            let ring = canvasRect(annotation.boundingRect).insetBy(dx: -2, dy: -2)
            context.stroke(Path(ellipseIn: ring),
                           with: .color(.editorAccent.opacity(0.9)),
                           style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }

    /// A white square with an accent border at an image-space point — the grabbable selection handle.
    private func drawHandle(at imagePoint: CGPoint, in context: inout GraphicsContext) {
        let point = transform.canvasPoint(fromImagePixel: imagePoint)
        let box = CGRect(x: point.x - handleSize / 2, y: point.y - handleSize / 2,
                         width: handleSize, height: handleSize)
        context.fill(Path(roundedRect: box, cornerRadius: 1.5), with: .color(.white))
        context.stroke(Path(roundedRect: box, cornerRadius: 1.5),
                       with: .color(.editorAccent), lineWidth: 1)
    }

    /// An image-pixel rectangle mapped to canvas points for drawing.
    private func canvasRect(_ imageRect: CGRect) -> CGRect {
        let origin = transform.canvasPoint(fromImagePixel: imageRect.origin)
        return CGRect(x: origin.x, y: origin.y,
                      width: imageRect.width * transform.scale,
                      height: imageRect.height * transform.scale)
    }
}

private extension CGRect {
    var nonEmpty: CGRect? { isEmpty ? nil : self }
}

/// The on-canvas text field for an Editable Annotation's label (CONTEXT.md): a borderless, transparent
/// `NSTextField` so typing happens directly on the canvas at the fit-scale. It grabs focus on appear,
/// reports the string plus its fitted size on every keystroke (the model converts that to the box in
/// image space), and leaves committing to the shell — Escape and click-away both route through the
/// engine's `commitTextEditing`.
private struct InlineTextEditor: NSViewRepresentable {
    let text: String
    let pointSize: CGFloat
    let color: Color
    let onChange: (String, CGSize) -> Void

    func makeNSView(context: Context) -> NSTextField {
        let field = FocusOnAppearTextField(string: text)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        field.lineBreakMode = .byClipping
        field.delegate = context.coordinator
        field.translatesAutoresizingMaskIntoConstraints = false
        apply(pointSize: pointSize, color: color, to: field)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.onChange = onChange
        let sizeBefore = field.intrinsicContentSize
        apply(pointSize: pointSize, color: color, to: field)
        if field.stringValue != text { field.stringValue = text }
        // A Size pick mid-edit changes the metrics without a keystroke; re-report the fitted size
        // (next tick — this runs during view update) so the label's box never goes stale.
        let sizeAfter = field.intrinsicContentSize
        if sizeAfter != sizeBefore, !field.stringValue.isEmpty {
            let string = field.stringValue
            let report = onChange
            DispatchQueue.main.async { report(string, sizeAfter) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    private func apply(pointSize: CGFloat, color: Color, to field: NSTextField) {
        field.font = .systemFont(ofSize: max(pointSize, 1), weight: .semibold)
        field.textColor = NSColor(color)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var onChange: (String, CGSize) -> Void
        init(onChange: @escaping (String, CGSize) -> Void) { self.onChange = onChange }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            onChange(field.stringValue, field.intrinsicContentSize)
        }
    }
}

/// An empty borderless label field is invisible until its caret blinks, so the caret *is* the
/// placement feedback. Claiming first responder the instant the field joins the window — rather than
/// hopping through `DispatchQueue.main.async`, whose block can stall until the placing click is
/// released while the run loop is in event-tracking mode — makes the field appear on the same gesture
/// that placed it.
private final class FocusOnAppearTextField: NSTextField {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        window?.makeFirstResponder(self)
    }
}

/// A quiet checkerboard — two near-equal grays, smaller and lower-contrast than Shottr's — that shows
/// the screenshot bounds without competing with the capture (CONTEXT.md "Canvas Background").
private struct CheckerboardBackground: View {
    private let cell: CGFloat = 9

    var body: some View {
        Canvas { context, size in
            let columns = Int(ceil(size.width / cell))
            let rows = Int(ceil(size.height / cell))
            let light = Color(nsColor: .windowBackgroundColor)
            let dark = Color.primary.opacity(0.045)

            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(light))
            for row in 0..<rows {
                for column in 0..<columns where (row + column).isMultiple(of: 2) {
                    let rect = CGRect(x: CGFloat(column) * cell, y: CGFloat(row) * cell,
                                      width: cell, height: cell)
                    context.fill(Path(rect), with: .color(dark))
                }
            }
        }
    }
}
