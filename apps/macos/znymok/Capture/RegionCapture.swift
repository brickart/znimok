import CoreGraphics

enum RegionCaptureResult: Equatable {
    case success(region: CGRect)
    case cancelled
}

/// Pure state machine for region selection drag behavior.
///
/// AppKit-free so that drag selection logic is unit-testable in isolation.
/// The live overlay wiring lives in CaptureOverlayWindow.
@MainActor
final class RegionCaptureSession {
    private static let minimumSize: CGFloat = 6
    private(set) var currentRegion: CGRect?
    private var dragStart: CGPoint?

    func startDrag(at point: CGPoint) {
        dragStart = point
        currentRegion = CGRect(origin: point, size: .zero)
    }

    func updateDrag(to point: CGPoint) {
        guard let start = dragStart else { return }
        currentRegion = .fromCorners(start, point)
    }

    /// Finalizes the drag. Selections smaller than 6x6 pt cancel silently
    /// so accidental tiny drags do not open junk screenshots.
    func endDrag(at point: CGPoint) -> RegionCaptureResult {
        guard let start = dragStart else { return .cancelled }
        let region = CGRect.fromCorners(start, point)
        dragStart = nil
        currentRegion = nil
        guard region.width >= Self.minimumSize,
              region.height >= Self.minimumSize else {
            return .cancelled
        }
        return .success(region: region)
    }

    @discardableResult
    func cancel() -> RegionCaptureResult {
        dragStart = nil
        currentRegion = nil
        return .cancelled
    }
}

extension CGRect {
    static func fromCorners(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(b.x - a.x),
            height: abs(b.y - a.y)
        )
    }
}
