import SwiftUI

extension Color {
    /// The Default Annotation Style orange-red, built from the single `EditorAccent` source of truth
    /// (CONTEXT.md). Used for the Copy button, the selected-tool wash, and the style placeholder.
    static let editorAccent = Color(red: EditorAccent.red,
                                    green: EditorAccent.green,
                                    blue: EditorAccent.blue)
}

extension RGBAColor {
    /// The SwiftUI bridge for drawing an annotation's color on the canvas overlay.
    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
