import CoreGraphics

/// Composites the captured image and its annotations into a single bitmap at the capture's **full
/// pixel resolution** — the basis of MVP Export (Copy Image, Save PNG). The output is the screenshot
/// bounds only: no checkerboard Canvas Background, no editor padding, no chrome.
///
/// Slice 1 has no annotation engine yet, so the flatten is effectively identity — it re-draws the
/// un-annotated image at full resolution. Slice 2 paints the ordered annotations on top here, in
/// image-pixel space (ADR 0007), and Copy/Save keep working unchanged.
enum EditorFlatten {
    /// Render the prepared result as a full-resolution `CGImage` of exactly the screenshot bounds.
    static func flatten(_ captured: CapturedImage) -> CGImage {
        let image = captured.cgImage
        let width = image.width
        let height = image.height
        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            // A context should always be creatable for a captured image; fall back to the raw image
            // rather than crashing the export path.
            return image
        }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        // Slice 2: draw annotations here, scaled into pixel space, before making the image.
        return context.makeImage() ?? image
    }
}
