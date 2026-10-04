import CoreText
import Foundation
import os

/// The single source of the fonts annotations render in (CONTEXT.md "Playpen Sans"), and of where a
/// Text label's glyphs sit in its box. The live canvas, the inline editing field and the export all ask
/// here, so a label is drawn in the same face, weight, size *and position* everywhere — the field never
/// reflows on commit and the export matches the preview.
///
/// Playpen Sans is loaded straight from the bundled variable TTF via `CTFontManagerCreateFontDescriptorsFromURL`
/// — no process-wide registration, no Info.plist key. Emphasis comes from the `wght` axis, never
/// faux-bold. `calt` (the seven-alternates shuffler) is left at Core Text's default — on — so repeated
/// letters vary contextually and identically on every redraw.
///
/// The text face follows the same single rough-or-crisp input the strokes take (ADR 0012), so strokes
/// and font switch together: `.rough` (**Hand-Drawn Style**) is Playpen Sans, `.crisp` (**Clean
/// Style**) the semibold system face text annotations had before it.
enum AnnotationFont {
    /// The `wght` axis value text annotations render at (axis range 100–800). 600 keeps the
    /// semibold presence the system-font labels had, so annotations hold up over busy screenshots.
    static let textWeight: CGFloat = 600

    /// The four-char `wght` axis tag as Core Text's variation-dictionary key.
    static let weightAxis: Int = 0x7767_6874 // 'wght'

    /// The bundled variable font's base descriptor, or `nil` if the resource is missing or unreadable
    /// (logged, and an assertion failure in debug builds — a release build falls back silently-but-logged
    /// to the system face so a label always renders).
    static let playpenSans: CTFontDescriptor? = {
        let resource = "PlaypenSans[wght].ttf"
        guard let url = Bundle(for: BundleToken.self)
                .url(forResource: "PlaypenSans[wght]", withExtension: "ttf") else {
            reportLoadFailure("\(resource) is missing from the bundle")
            return nil
        }
        guard let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = descriptors.first else {
            reportLoadFailure("\(resource) could not be read as a font")
            return nil
        }
        return first
    }()

    /// The optical size the Clean Style text face is pinned to (SF's text design, its smallest). The
    /// system font otherwise picks an optical size — and size-specific tracking — from the point size,
    /// so a label rendered at the canvas's point size and at the export's pixel size would differ in
    /// width by several percent. Pinned, its metrics scale linearly and the export matches the canvas.
    static let cleanOpticalSize: CGFloat = 17

    /// The Text annotation face at `size`: Playpen Sans at `textWeight` for `.rough`, the semibold
    /// system face at `cleanOpticalSize` for `.crisp`. Hand-drawn falls back to that system face too
    /// if the bundled font failed to load.
    static func text(size: CGFloat, rendering: RoughStroke.Rendering) -> CTFont {
        guard rendering == .rough, let base = playpenSans else {
            return semiboldSystem(size: size, opticalSize: cleanOpticalSize)
        }
        let variation = [weightAxis: textWeight] as CFDictionary
        let descriptor = CTFontDescriptorCreateCopyWithAttributes(
            base, [kCTFontVariationAttribute: variation] as CFDictionary)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    /// The face a Number Marker's digit renders in: the semibold system font, deliberately *not*
    /// Playpen Sans — a badge digit must read instantly at a glance. The same in both styles.
    static func numberMarker(size: CGFloat) -> CTFont {
        semiboldSystem(size: size)
    }

    /// Where a Text label's first baseline starts, in the same space as `box`: the box's left edge,
    /// one ascent of `text(size:rendering:)` below its top. The export draws here, the canvas pins the
    /// resolved `Text`'s first baseline here, and the inline field is offset so its field editor lands
    /// here — one point, so committing a label never moves a glyph, in either style.
    static func firstBaseline(in box: CGRect, fontSize: CGFloat, rendering: RoughStroke.Rendering) -> CGPoint {
        CGPoint(x: box.minX, y: box.minY + CTFontGetAscent(text(size: fontSize, rendering: rendering)))
    }

    /// The semibold system font at `size` (Helvetica if even that is unavailable), at `opticalSize`
    /// when given, else the system's automatic optical size for `size`.
    private static func semiboldSystem(size: CGFloat, opticalSize: CGFloat? = nil) -> CTFont {
        let base = CTFontCreateUIFontForLanguage(.system, size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        var attributes: [CFString: Any] = [
            kCTFontTraitsAttribute: [kCTFontWeightTrait: NSNumber(value: 0.3)] // ≈ semibold
        ]
        if let opticalSize { attributes[kCTFontOpticalSizeAttribute] = NSNumber(value: Double(opticalSize)) }
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
        return CTFontCreateCopyWithAttributes(base, size, nil, descriptor)
    }

    private static func reportLoadFailure(_ reason: String) {
        let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                         category: "Editor")
        log.error("Playpen Sans unavailable, falling back to the system font: \(reason, privacy: .public)")
        assertionFailure("Playpen Sans unavailable: \(reason)")
    }
}

/// Anchors `Bundle(for:)` to whichever bundle compiled this file — the app, or the test bundle that
/// compiles Core sources directly — so the font resource resolves in both.
private final class BundleToken {}
