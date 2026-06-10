import CoreGraphics

/// The export seam the Temporary Editor talks to (ADR 0004): write the flattened result to the
/// pasteboard (Copy Image) or to a user-chosen file via the native Save panel (Save PNG). The UI
/// depends only on this `Core` protocol; `EditorExportLive` is the real `NSPasteboard` / `NSSavePanel`
/// implementation, and a test can substitute a stub.
@MainActor
protocol EditorExportService {
    /// Copy the flattened image to the general pasteboard.
    func copyToPasteboard(_ image: CGImage)

    /// Present the native Save panel defaulted to `suggestedName` and write a PNG to the chosen URL.
    /// `completion` reports `true` on a successful write, `false` if the user cancels or the write
    /// fails — the editor stays open either way and only flashes success feedback on `true`.
    func savePNG(_ image: CGImage, suggestedName: String, completion: @escaping (Bool) -> Void)
}
