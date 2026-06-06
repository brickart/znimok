# ScreenCaptureKit is the screen-capture foundation

The deployment target is macOS 13, so ScreenCaptureKit (macOS 12.3+) is available. We use it
as the capture core for all layers rather than the legacy Core Graphics path
(`CGDisplayCreateImage` / `CGWindowListCreateImage`), because it is Apple's supported,
future-proof framework and integrates cleanly with the Screen Recording (TCC) permission
model that Layer 1 depends on. The trade-off is more async/setup ceremony than the older
synchronous calls — accepted because capture is the foundation every later layer builds on
and should not sit on a deprecated API.
