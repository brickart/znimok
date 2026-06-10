import AppKit
import SwiftUI

/// The editor canvas: the captured screenshot drawn at the fixed fit-scale on a subtle checkerboard
/// Canvas Background (CONTEXT.md), with the Editable Annotations and a selection overlay drawn on top
/// and pointer events routed into the `EditorState` engine. The fit math is the pure `CanvasTransform`
/// (ADR 0007), so on-screen drawing and image-space hit-testing share one mapping; the checkerboard
/// and selection chrome are editor-only and never reach the exported image (`EditorFlatten`).
struct EditorCanvasView: View {
    @ObservedObject var model: EditorModel

    /// Breathing room so the checkerboard frames the screenshot instead of butting against the edges.
    private let inset: CGFloat = 24

    var body: some View {
        GeometryReader { geometry in
            let transform = transform(in: geometry.size)
            let drawn = transform.canvasPointSize
            ZStack {
                CheckerboardBackground()
                ZStack {
                    Image(decorative: model.captured.cgImage, scale: model.captured.metrics.scale)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: drawn.width, height: drawn.height)
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
                    AnnotationLayer(model: model, transform: transform)
                        .frame(width: drawn.width, height: drawn.height)
                }
                .frame(width: drawn.width, height: drawn.height)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    /// The fit-scale transform for the current canvas — shared by the image frame, annotation drawing,
    /// and pointer hit-testing.
    private func transform(in available: CGSize) -> CanvasTransform {
        let pixelSize = CGSize(width: CGFloat(model.captured.cgImage.width),
                               height: CGFloat(model.captured.cgImage.height))
        let usable = CGSize(width: max(available.width - inset * 2, 1),
                            height: max(available.height - inset * 2, 1))
        return CanvasTransform.fitting(imagePixelSize: pixelSize,
                                       displayScale: model.captured.metrics.scale,
                                       availablePointSize: usable)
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

    var body: some View {
        Canvas { context, _ in
            for annotation in model.editor.annotations {
                draw(annotation, in: &context)
            }
            if let selected = model.editor.selectedAnnotation {
                drawSelection(of: selected, in: &context)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !isDragging {
                        isDragging = true
                        model.pointerDown(at: imagePoint(value.startLocation),
                                          handleRadius: handleGrab / transform.scale)
                    }
                    model.pointerDrag(to: imagePoint(value.location), shiftConstrained: Self.shiftHeld)
                }
                .onEnded { value in
                    model.pointerUp(at: imagePoint(value.location), shiftConstrained: Self.shiftHeld)
                    isDragging = false
                }
        )
    }

    /// The live Shift state read at gesture time — SwiftUI's `DragGesture` carries no modifier flags,
    /// so the shell asks AppKit, keeping the engine's Shift Constraints a pure value-level concern.
    private static var shiftHeld: Bool { NSEvent.modifierFlags.contains(.shift) }

    private func imagePoint(_ canvasPoint: CGPoint) -> CGPoint {
        transform.imagePixel(fromCanvasPoint: canvasPoint)
    }

    private func draw(_ annotation: Annotation, in context: inout GraphicsContext) {
        let color = annotation.style.strokeColor.color
        let lineWidth = annotation.style.strokeWidth * transform.scale
        switch annotation.shape {
        case .rectangle(let rect):
            context.stroke(Path(canvasRect(rect)), with: .color(color), lineWidth: lineWidth)
        case .arrow(let start, let end):
            context.stroke(arrowPath(from: start, to: end, strokeWidth: annotation.style.strokeWidth),
                           with: .color(color),
                           style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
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

    private func drawSelection(of annotation: Annotation, in context: inout GraphicsContext) {
        switch annotation.shape {
        case .rectangle:
            let rect = canvasRect(annotation.shape.boundingRect)
            // A faint accent outline plus solid corner/edge handles — the Preview/Finder selection feel.
            context.stroke(Path(rect),
                           with: .color(.editorAccent.opacity(0.9)),
                           style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            for handle in ResizeHandle.allCases {
                drawHandle(at: handle.position(in: annotation.shape.boundingRect), in: &context)
            }
        case .arrow(let start, let end):
            // No bounding outline for an arrow — just the two endpoint handles, drawn over the shaft.
            drawHandle(at: start, in: &context)
            drawHandle(at: end, in: &context)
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
