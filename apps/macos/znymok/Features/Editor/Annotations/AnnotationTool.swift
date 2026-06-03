import Foundation

/// The active editor tool — what happens when the user interacts with the canvas.
enum AnnotationTool: String, Equatable, CaseIterable {
    case selectMove
    case arrow
    case rectangle
    case text
    case blur
}
