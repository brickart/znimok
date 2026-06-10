import AppKit
import ImageIO
import UniformTypeIdentifiers

/// The real `EditorExportService` (ADR 0004 — the impure shell): Copy Image writes the flattened
/// result to the general `NSPasteboard`; Save PNG runs the native `NSSavePanel` and encodes a PNG to
/// the chosen URL. Both leave the editor window open — export is an explicit action, not document
/// persistence (CONTEXT.md "MVP Export").
@MainActor
final class EditorExportLive: EditorExportService {

    func copyToPasteboard(_ image: CGImage) {
        let nsImage = NSImage(cgImage: image, size: .zero)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([nsImage])
    }

    func savePNG(_ image: CGImage, suggestedName: String, completion: @escaping (Bool) -> Void) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = suggestedName
        panel.canCreateDirectories = true

        panel.begin { response in
            guard response == .OK, let url = panel.url else {
                completion(false)
                return
            }
            completion(Self.writePNG(image, to: url))
        }
    }

    /// Encode `image` as PNG to `url`. Returns whether the write succeeded.
    private static func writePNG(_ image: CGImage, to url: URL) -> Bool {
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            return false
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination)
    }
}
