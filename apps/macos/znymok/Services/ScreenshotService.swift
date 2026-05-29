import Foundation
import AppKit
import CoreGraphics

final class ScreenshotService {
    /// Captures a Retina-quality image of viewRegion on screen.
    ///
    /// viewRegion is in the overlay view coordinate space (origin at bottom-left of screen, Y-up).
    /// Converts to Quartz global coordinates (origin at top-left of main screen, Y-down) before
    /// calling CGWindowListCreateImage.
    ///
    /// Requires Screen Recording permission (NSScreenCaptureUsageDescription in Info.plist).
    /// Returns nil if capture fails (e.g. permission denied).
    func captureRegion(_ viewRegion: CGRect, on screen: NSScreen) -> CGImage? {
        let mainHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let quartzRect = CGRect(
            x: screen.frame.minX + viewRegion.minX,
            y: mainHeight - screen.frame.minY - viewRegion.minY - viewRegion.height,
            width: viewRegion.width,
            height: viewRegion.height
        )
        return CGWindowListCreateImage(
            quartzRect,
            .optionOnScreenOnly,
            kCGNullWindowID,
            .bestResolution
        )
    }
}
