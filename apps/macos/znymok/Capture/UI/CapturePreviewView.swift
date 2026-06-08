import SwiftUI

/// The throwaway Layer 1 Capture Preview (CONTEXT.md "Capture Preview"): just the captured image and
/// a small pixel-dimensions/scale label for verification. Deliberately minimal — no toolbar, no
/// tools, no checkerboard, no history — so nobody mistakes it for the Temporary Editor that replaces
/// it in Layer 3.
struct CapturePreviewView: View {
    let captured: CapturedImage

    var body: some View {
        VStack(spacing: 0) {
            Image(decorative: captured.cgImage, scale: captured.metrics.scale)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(captured.metrics.label)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.vertical, 6)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
