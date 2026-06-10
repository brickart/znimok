import SwiftUI

extension Color {
    /// The Default Annotation Style orange-red, built from the single `EditorAccent` source of truth
    /// (CONTEXT.md). Used for the Copy button, the selected-tool wash, and the style placeholder.
    static let editorAccent = Color(red: EditorAccent.red,
                                    green: EditorAccent.green,
                                    blue: EditorAccent.blue)
}
