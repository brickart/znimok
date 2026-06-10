import SwiftUI

/// The editor canvas: the captured screenshot drawn at the fixed fit-scale on a subtle checkerboard
/// Canvas Background (CONTEXT.md). Small captures sit centered at ~1:1; large captures shrink to fit
/// the available space. The fit math is the pure `CanvasTransform` (ADR 0007), so on-screen layout
/// and (Slice 2) hit-testing share one mapping. The checkerboard is editor-only chrome and never
/// reaches the exported image (`EditorFlatten`).
struct EditorCanvasView: View {
    let captured: CapturedImage

    /// Breathing room so the checkerboard frames the screenshot instead of butting against the edges.
    private let inset: CGFloat = 24

    var body: some View {
        GeometryReader { geometry in
            let drawn = drawnSize(in: geometry.size)
            ZStack {
                CheckerboardBackground()
                Image(decorative: captured.cgImage, scale: captured.metrics.scale)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: drawn.width, height: drawn.height)
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    /// The screenshot's drawn size in points for the current canvas, via the fit-scale transform.
    private func drawnSize(in available: CGSize) -> CGSize {
        let pixelSize = CGSize(width: CGFloat(captured.cgImage.width),
                               height: CGFloat(captured.cgImage.height))
        let usable = CGSize(width: max(available.width - inset * 2, 1),
                            height: max(available.height - inset * 2, 1))
        return CanvasTransform.fitting(imagePixelSize: pixelSize,
                                       displayScale: captured.metrics.scale,
                                       availablePointSize: usable).canvasPointSize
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
