import CoreText
import Foundation

/// The single source of the font Text annotations render in (CONTEXT.md "Playpen Sans"). The live
/// canvas, the inline editing field and the export all ask here, so a label is drawn in the same face,
/// weight and size everywhere — the field never reflows on commit and the export matches the preview.
///
/// Playpen Sans is loaded straight from the bundled variable TTF via `CTFontManagerCreateFontDescriptorsFromURL`
/// — no process-wide registration, no Info.plist key. Emphasis comes from the `wght` axis, never
/// faux-bold. `calt` (the seven-alternates shuffler) is left at Core Text's default — on — so repeated
/// letters vary contextually and identically on every redraw.
///
/// **Clean Style** (#79) will branch here — swapping `text(size:)` for `system(size:)` — once it exists.
enum AnnotationFont {
    /// The `wght` axis value text annotations render at (axis range 100–800). 600 keeps the
    /// semibold presence the system-font labels had, so annotations hold up over busy screenshots.
    static let textWeight: CGFloat = 600

    /// The four-char `wght` axis tag as Core Text's variation-dictionary key.
    static let weightAxis: Int = 0x7767_6874 // 'wght'

    /// The bundled variable font's base descriptor, or `nil` if the resource is missing or unreadable.
    static let playpenSans: CTFontDescriptor? = {
        guard let url = Bundle(for: BundleToken.self)
                .url(forResource: "PlaypenSans[wght]", withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        else { return nil }
        return descriptors.first
    }()

    /// Playpen Sans at `size` and `textWeight`; falls back to the semibold system font if the
    /// bundled font failed to load, so a label always renders.
    static func text(size: CGFloat) -> CTFont {
        guard let base = playpenSans else { return system(size: size) }
        let variation = [weightAxis: textWeight] as CFDictionary
        let descriptor = CTFontDescriptorCreateCopyWithAttributes(
            base, [kCTFontVariationAttribute: variation] as CFDictionary)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    /// The semibold system font at `size` (Helvetica if even that is unavailable) — the fallback for
    /// `text(size:)` and the face Number Marker digits use.
    static func system(size: CGFloat) -> CTFont {
        let base = CTFontCreateUIFontForLanguage(.system, size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        let traits = [kCTFontWeightTrait: NSNumber(value: 0.3)] as CFDictionary // ≈ semibold
        let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontTraitsAttribute: traits] as CFDictionary)
        return CTFontCreateCopyWithAttributes(base, size, nil, descriptor)
    }
}

/// Anchors `Bundle(for:)` to whichever bundle compiled this file — the app, or the test bundle that
/// compiles Core sources directly — so the font resource resolves in both.
private final class BundleToken {}
