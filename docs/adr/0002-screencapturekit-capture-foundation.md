# ScreenCaptureKit is the screen-capture foundation

The deployment target is macOS 14, so ScreenCaptureKit (macOS 12.3+) is available — and at
macOS 14 specifically we get `SCScreenshotManager.captureImage(...)`, a one-shot async call
returning a `CGImage` without standing up an `SCStream` just to grab a single still. We use
ScreenCaptureKit as the capture core for all layers rather than the legacy Core Graphics path
(`CGDisplayCreateImage` / `CGWindowListCreateImage`), because it is Apple's supported,
future-proof framework, it is the same path the system screenshot uses, and it integrates
cleanly with the Screen Recording (TCC) permission model that Layer 1 depends on. Its content
filter (`SCContentFilter` excluding specific windows) is also what lets Layer 2 keep a live
dimming overlay out of the captured frame. The trade-off is more async ceremony than the old
synchronous calls — much reduced by `SCScreenshotManager` for stills, and accepted regardless
because capture is the foundation every later layer builds on and should not sit on a
deprecated API.
