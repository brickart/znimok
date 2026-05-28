import Foundation

/// A single Temporary Editor session — the screenshot the user is currently preparing to share.
///
/// Znymok keeps at most one of these alive at a time (enforced by `AppShell`). The MVP shell only
/// needs session identity; later Capture-to-Editor work attaches the captured image and editor state.
struct EditorSession: Identifiable, Equatable {
    let id: UUID

    init(id: UUID = UUID()) {
        self.id = id
    }
}
