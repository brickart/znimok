import Foundation
import AppKit

/// A single Temporary Editor session — the screenshot the user is currently preparing to share.
///
/// Znymok keeps at most one of these alive at a time (enforced by `AppShell`).
struct EditorSession: Identifiable, Equatable {
    let id: UUID
    /// The captured image. Nil until Region Capture integration is complete (issue #5).
    let image: NSImage?

    init(id: UUID = UUID(), image: NSImage? = nil) {
        self.id = id
        self.image = image
    }

    static func == (lhs: EditorSession, rhs: EditorSession) -> Bool {
        lhs.id == rhs.id
    }
}
