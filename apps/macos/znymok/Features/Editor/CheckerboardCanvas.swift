import SwiftUI
import AppKit

/// The screenshot canvas: subtle checkerboard background with the captured image centred on top.
///
/// Small captures are centred in the available space; large captures are constrained by the
/// window's maximum size (set by EditorWindowController). The checkerboard makes screenshot
/// bounds visible without visual noise (PRD user story #36).
struct CheckerboardCanvas: View {
    let image: NSImage?
    let zoomLevel: CGFloat

    var body: some View {
        GeometryReader { _ in
            ZStack {
                CheckerboardPattern()
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(zoomLevel)
                        .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
                } else {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.15))
                        .frame(width: 400, height: 300)
                        .overlay(
                            Text("Waiting for capture…")
                                .foregroundStyle(.secondary)
                                .font(.callout)
                        )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .clipped()
    }
}

private struct CheckerboardPattern: View {
    private let cellSize: CGFloat = 8
    private let light = Color(white: 0.95)
    private let dark  = Color(white: 0.88)

    var body: some View {
        Canvas { context, size in
            let cols = Int(ceil(size.width  / cellSize)) + 1
            let rows = Int(ceil(size.height / cellSize)) + 1
            for row in 0..<rows {
                for col in 0..<cols {
                    let isLight = (row + col) % 2 == 0
                    let rect = CGRect(
                        x: CGFloat(col) * cellSize,
                        y: CGFloat(row) * cellSize,
                        width: cellSize, height: cellSize
                    )
                    context.fill(Path(rect), with: .color(isLight ? light : dark))
                }
            }
        }
    }
}
