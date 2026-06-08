import AppKit
import CoreGraphics
import ScreenCaptureKit
import os.log

/// The impure screen-capture shell (ADR 0004): a one-shot full-display capture via
/// `SCScreenshotManager.captureImage(...)` (ADR 0002) — no `SCStream` lifecycle for a single still.
/// Captures the **active display** (the one containing the cursor when the trigger fires), excludes
/// the mouse cursor (`showsCursor = false`), and reads the **live** screen, so a playing video stays
/// mid-frame in the result. Keeping the read live — rather than freezing a frame — is what lets
/// Layer 2's dimming overlay drop in via `SCContentFilter` window exclusion. Verified by
/// hand-running.
@MainActor
final class CaptureLive: ScreenCapture {
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "Capture")

    enum CaptureError: Error {
        /// No `SCDisplay` matched the active screen — there is nothing to capture.
        case noActiveDisplay
    }

    func captureActiveDisplay() async throws -> CapturedImage {
        let content = try await SCShareableContent.excludingDesktopWindows(
            false, onScreenWindowsOnly: false)
        guard let (display, scale) = activeDisplay(among: content.displays) else {
            throw CaptureError.noActiveDisplay
        }

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.showsCursor = false
        // `SCDisplay` dimensions are in points; scale up to native pixels so the still is full Retina
        // resolution rather than a downscaled point-sized image.
        config.width = Int((CGFloat(display.width) * scale).rounded())
        config.height = Int((CGFloat(display.height) * scale).rounded())

        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        let metrics = CapturedImageMetrics(pixelWidth: image.width, pixelHeight: image.height, scale: scale)
        log.notice("Captured active display: \(image.width, privacy: .public)×\(image.height, privacy: .public) px @\(scale, privacy: .public)x")
        return CapturedImage(cgImage: image, metrics: metrics)
    }

    func captureRegion(_ selection: RegionSelection,
                       excludingWindowIDs: [CGWindowID]) async throws -> CapturedImage {
        let content = try await SCShareableContent.excludingDesktopWindows(
            false, onScreenWindowsOnly: false)
        guard let (display, scale) = activeDisplay(among: content.displays) else {
            throw CaptureError.noActiveDisplay
        }

        let bounds = CGRect(x: 0, y: 0, width: CGFloat(display.width), height: CGFloat(display.height))
        let clamped = selection.clamped(to: bounds)
        let regionConfig = RegionCaptureConfig.derive(
            selection: clamped, scale: scale, excludingWindowIDs: excludingWindowIDs)

        // Map the pure config's window IDs onto live `SCWindow`s — empty until the overlay arrives.
        let excludedWindows = content.windows.filter { regionConfig.excludedWindowIDs.contains($0.windowID) }
        let filter = SCContentFilter(display: display, excludingWindows: excludedWindows)
        let config = SCStreamConfiguration()
        config.showsCursor = false
        // `sourceRect` selects the region (points); width/height set the output buffer to native pixels
        // so the crop is full Retina resolution rather than a downscaled point-sized image.
        config.sourceRect = regionConfig.sourceRect
        config.width = regionConfig.pixelWidth
        config.height = regionConfig.pixelHeight

        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        let metrics = CapturedImageMetrics(pixelWidth: image.width, pixelHeight: image.height, scale: scale)
        log.notice("Captured region: \(image.width, privacy: .public)×\(image.height, privacy: .public) px @\(scale, privacy: .public)x")
        return CapturedImage(cgImage: image, metrics: metrics)
    }

    /// The display containing the cursor (the active display) and its backing scale, matched from
    /// `NSScreen` to ScreenCaptureKit's `SCDisplay` list by display ID. Falls back to the main screen
    /// if the cursor isn't inside any screen's frame.
    private func activeDisplay(among displays: [SCDisplay]) -> (SCDisplay, CGFloat)? {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let screen,
              let screenNumber = screen.deviceDescription[.screenNumber] as? NSNumber else { return nil }
        let displayID = screenNumber.uint32Value
        guard let display = displays.first(where: { $0.displayID == displayID }) else { return nil }
        return (display, screen.backingScaleFactor)
    }
}

private extension NSDeviceDescriptionKey {
    /// The `NSScreen.deviceDescription` key whose value is the screen's `CGDirectDisplayID`, used to
    /// match an `NSScreen` to its `SCDisplay`.
    static let screenNumber = NSDeviceDescriptionKey("NSScreenNumber")
}
