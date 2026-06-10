import CoreGraphics

/// The **Default Annotation Style** orange-red (CONTEXT.md) as raw RGB components — the single source
/// of truth shared by the Editor Header accent (Copy button, selected tool wash, style placeholder)
/// and, from Slice 2, the annotations themselves. Kept view-free in `Core` so both the SwiftUI shell
/// and the pure annotation model reference the *same* constant rather than two drifting copies.
enum EditorAccent {
    static let red: CGFloat = 0.93
    static let green: CGFloat = 0.30
    static let blue: CGFloat = 0.16
}
