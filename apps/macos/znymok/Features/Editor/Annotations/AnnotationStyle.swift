import Foundation

enum AnnotationColor: String, Equatable, CaseIterable {
    case orangeRed
    case red
    case yellow
    case green
    case blue
    case white
    case black
}

enum StrokeWidth: String, Equatable, CaseIterable {
    case ultraThin
    case thin
    case medium
    case wide
}

enum TextSize: String, Equatable, CaseIterable {
    case small
    case medium
    case large
}

enum RectFill: Equatable {
    case none
    case filled(AnnotationColor)
}

enum RedactionMode: String, Equatable, CaseIterable {
    case pixelate
    case blur
}

enum RedactionStrength: String, Equatable, CaseIterable {
    case light
    case medium
    case strong
}

/// Style properties for an annotation — color, stroke, text size, fill, and redaction settings.
struct AnnotationStyle: Equatable {
    var color: AnnotationColor
    var strokeWidth: StrokeWidth
    var textSize: TextSize
    var rectFill: RectFill
    var redactionMode: RedactionMode
    var redactionStrength: RedactionStrength

    /// Default MVP style: high-visibility orange-red, medium stroke, strong pixelation.
    static let `default` = AnnotationStyle(
        color: .orangeRed,
        strokeWidth: .medium,
        textSize: .medium,
        rectFill: .none,
        redactionMode: .pixelate,
        redactionStrength: .strong
    )
}
