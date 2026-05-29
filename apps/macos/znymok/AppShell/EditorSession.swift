import Foundation
import CoreGraphics

/// A single Temporary Editor session — the screenshot the user is currently preparing to share.
///
/// Znymok keeps at most one of these alive at a time (enforced by AppShell). image holds the
/// Retina-quality capture; later Editor slices attach annotation and history state.
struct EditorSession: Identifiable, Equatable {
    let id: UUID
    let image: CGImage?

    init(id: UUID = UUID(), image: CGImage? = nil) {
        self.id = id
        self.image = image
    }

    static func == (lhs: EditorSession, rhs: EditorSession) -> Bool {
        lhs.id == rhs.id
    }
}
