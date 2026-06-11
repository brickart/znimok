import CoreGraphics
import Foundation

/// The pure effect math behind Manual Redaction (ADR 0008): strength → pixelation cell size in
/// image pixels, and the cell-averaged patch sampled from the **original screenshot pixels** only —
/// never the composited annotations. The canvas preview and the export flatten both render
/// redactions through this one Core, so a "looked hidden on canvas, exported readable" mismatch is
/// structurally impossible.
enum RedactionEffect {

    /// Discrete hiding power (CONTEXT.md "Manual Redaction"). Slice 2 ships the tool fixed at
    /// `.strong`; the Contextual Modifier that exposes the choice arrives with the styling slices.
    enum Strength: CaseIterable, Equatable {
        case light, medium, strong

        /// The pixelation cell's edge in display points — a density-independent measure of hiding
        /// power. `cellSize(for:displayScale:)` converts it to image pixels per capture.
        var cellPoints: CGFloat {
            switch self {
            case .light: return 6
            case .medium: return 10
            case .strong: return 16
            }
        }
    }

    /// The fixed Slice-2 default: strong Pixelate.
    static let defaultStrength: Strength = .strong

    /// The pixelation cell size in **image pixels** for a capture at `displayScale`. Strength is
    /// defined in image pixels (zoom never changes it) but density-aware — a Retina capture gets
    /// double the pixels per cell — so hiding power is equal across display densities.
    static func cellSize(for strength: Strength, displayScale: CGFloat) -> CGFloat {
        strength.cellPoints * max(displayScale, 1)
    }

    /// The original screenshot decoded to raw pixels — built once per capture (the base image never
    /// changes, ADR 0008) and sampled for every patch, so a redaction can never pick up annotation
    /// pixels no matter what is drawn beneath or over it.
    struct Source {
        let width: Int
        let height: Int
        /// RGBA8 premultiplied, row 0 at the image's top — the same y-down orientation as the
        /// annotation geometry (ADR 0007), so sampling needs no flips.
        private let pixels: [UInt8]

        init?(image: CGImage) {
            let width = image.width
            let height = image.height
            guard width > 0, height > 0 else { return nil }
            var data = [UInt8](repeating: 0, count: width * height * 4)
            let drawn: Bool = data.withUnsafeMutableBytes { buffer in
                guard let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            guard drawn else { return nil }
            self.width = width
            self.height = height
            self.pixels = data
        }

        /// The pixelated patch covering `rect`: each cell of a grid anchored at the **image origin**
        /// is filled with the average of the original pixels under the whole cell. Anchoring to the
        /// image (not the rect) means overlapping redactions agree exactly in their overlap —
        /// single-pass, no double pixelation — and moving an edge never re-colors interior cells.
        /// Returns the integral portion of `rect` inside the image plus its rendered bitmap, or
        /// `nil` when `rect` misses the image entirely.
        func patch(for rect: CGRect, cellSize: CGFloat) -> (rect: CGRect, image: CGImage)? {
            let bounds = CGRect(x: 0, y: 0, width: width, height: height)
            let target = rect.intersection(bounds).integral.intersection(bounds)
            guard target.width >= 1, target.height >= 1 else { return nil }

            let cell = max(cellSize, 1)
            let targetX = Int(target.minX), targetY = Int(target.minY)
            let targetWidth = Int(target.width), targetHeight = Int(target.height)

            var output = [UInt8](repeating: 0, count: targetWidth * targetHeight * 4)
            let firstColumn = Int(floor(target.minX / cell)), lastColumn = Int(floor((target.maxX - 1) / cell))
            let firstRow = Int(floor(target.minY / cell)), lastRow = Int(floor((target.maxY - 1) / cell))

            for row in firstRow...lastRow {
                let cellMinY = max(Int(floor(CGFloat(row) * cell)), 0)
                let cellMaxY = min(Int(floor(CGFloat(row + 1) * cell)), height)
                for column in firstColumn...lastColumn {
                    let cellMinX = max(Int(floor(CGFloat(column) * cell)), 0)
                    let cellMaxX = min(Int(floor(CGFloat(column + 1) * cell)), width)
                    let average = averageColor(x: cellMinX..<cellMaxX, y: cellMinY..<cellMaxY)
                    fill(&output, with: average,
                         x: max(cellMinX, targetX)..<min(cellMaxX, targetX + targetWidth),
                         y: max(cellMinY, targetY)..<min(cellMaxY, targetY + targetHeight),
                         patchOriginX: targetX, patchOriginY: targetY, patchWidth: targetWidth)
                }
            }

            // The provider owns a copy of the bytes, so the patch image stays valid however long the
            // canvas caches it.
            guard let provider = CGDataProvider(data: Data(output) as CFData),
                  let image = CGImage(
                    width: targetWidth, height: targetHeight,
                    bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: targetWidth * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                    provider: provider, decode: nil, shouldInterpolate: false,
                    intent: .defaultIntent
                  ) else { return nil }
            return (target, image)
        }

        /// The mean RGBA of the original pixels over a cell. Averaging the premultiplied channels is
        /// the correct box filter; screenshots are opaque so alpha stays 255 throughout.
        private func averageColor(x: Range<Int>, y: Range<Int>) -> (UInt8, UInt8, UInt8, UInt8) {
            var sums = (0, 0, 0, 0)
            for row in y {
                var offset = (row * width + x.lowerBound) * 4
                for _ in x {
                    sums.0 += Int(pixels[offset])
                    sums.1 += Int(pixels[offset + 1])
                    sums.2 += Int(pixels[offset + 2])
                    sums.3 += Int(pixels[offset + 3])
                    offset += 4
                }
            }
            let count = max(x.count * y.count, 1)
            return (UInt8(sums.0 / count), UInt8(sums.1 / count),
                    UInt8(sums.2 / count), UInt8(sums.3 / count))
        }

        private func fill(_ output: inout [UInt8], with color: (UInt8, UInt8, UInt8, UInt8),
                          x: Range<Int>, y: Range<Int>,
                          patchOriginX: Int, patchOriginY: Int, patchWidth: Int) {
            guard !x.isEmpty, !y.isEmpty else { return }
            for row in y {
                var offset = ((row - patchOriginY) * patchWidth + (x.lowerBound - patchOriginX)) * 4
                for _ in x {
                    output[offset] = color.0
                    output[offset + 1] = color.1
                    output[offset + 2] = color.2
                    output[offset + 3] = color.3
                    offset += 4
                }
            }
        }
    }
}
