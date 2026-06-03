import SwiftUI

/// Overlay that renders redaction annotation placeholders and handles drag-to-create
/// when the Blur tool is active (PRD #68–#75, issue #11).
struct ManualRedactionView: View {
    @ObservedObject var canvas: AnnotationCanvas

    @State private var dragOrigin: CGPoint?
    @State private var dragCurrent: CGPoint?

    var body: some View {
        ZStack {
            annotationOverlays
            dragPreview
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .local)
                .onChanged(handleDragChange)
                .onEnded(handleDragEnd)
        )
    }

    @ViewBuilder
    private var annotationOverlays: some View {
        ForEach(canvas.annotations) { annotation in
            if let bounds = blurBounds(for: annotation.geometry) {
                RedactionOverlayView(
                    bounds: bounds,
                    style: annotation.style,
                    isSelected: canvas.selectedID == annotation.id
                )
                .onTapGesture {
                    if canvas.activeTool == .selectMove {
                        canvas.select(annotation.id)
                    }
                }
            }
        }
    }

    private func blurBounds(for geometry: AnnotationGeometry) -> CGRect? {
        if case .blur(let bounds) = geometry { return bounds }
        return nil
    }

    @ViewBuilder
    private var dragPreview: some View {
        if let origin = dragOrigin, let current = dragCurrent,
           canvas.activeTool == .blur {
            let rect = normalizedRect(from: origin, to: current)
            RedactionDragPreview(rect: rect)
        }
    }

    private func handleDragChange(_ value: DragGesture.Value) {
        guard canvas.activeTool == .blur else { return }
        if dragOrigin == nil { dragOrigin = value.startLocation }
        dragCurrent = value.location
    }

    private func handleDragEnd(_ value: DragGesture.Value) {
        defer {
            dragOrigin = nil
            dragCurrent = nil
        }
        guard canvas.activeTool == .blur, let origin = dragOrigin else { return }
        let bounds = normalizedRect(from: origin, to: value.location)
        guard bounds.width >= 6, bounds.height >= 6 else { return }
        canvas.add(Annotation(geometry: .blur(bounds: bounds), style: canvas.currentStyle))
    }

    private func normalizedRect(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }
}

private struct RedactionOverlayView: View {
    let bounds: CGRect
    let style: AnnotationStyle
    let isSelected: Bool

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.black.opacity(0.45))
            Image(systemName: modeIcon)
                .foregroundStyle(.white.opacity(0.55))
            if isSelected {
                Rectangle()
                    .stroke(Color.accentColor, lineWidth: 2)
            }
        }
        .frame(width: bounds.width, height: bounds.height)
        .position(x: bounds.midX, y: bounds.midY)
    }

    private var modeIcon: String {
        switch style.redactionMode {
        case .pixelate: "squareshape.split.2x2"
        case .blur:     "drop.fill"
        }
    }
}

private struct RedactionDragPreview: View {
    let rect: CGRect

    var body: some View {
        Rectangle()
            .fill(.black.opacity(0.25))
            .overlay(Rectangle().stroke(.white.opacity(0.6), lineWidth: 1))
            .frame(width: max(rect.width, 1), height: max(rect.height, 1))
            .position(x: rect.midX, y: rect.midY)
    }
}
