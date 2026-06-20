# Znymok Roadmap

Locked 2026-06-12 (grill session). Supersedes the layer list in ADR 0001 beyond Layer 4:
the rebuild process (vertical, independently runnable layers with pure cores) is unchanged,
but the original "Layer 5 = Apple Intelligence" is re-sequenced below.

**Status:** Layers 1–4 are merged — the MVP Toolset is complete.

## Sequence

### Mini-layer · Ship the MVP
Preferences window (global shortcut recorder, launch-at-login, about/version),
first DMG via `scripts/build-dmg.sh`, dogfood daily. Nothing else starts before
this is done — dogfooding signal feeds every later priority.

### Layer 5 · Editor depth
Crop, Line, Ellipse, Number markers.
Out: freehand pen (rare for technical screenshots), eraser (select + delete covers it).
Crop's interactions with annotations and zoom are the design core of this layer.

### 🚩 Milestone · Friends Release (v0.x beta)
Ships after Layer 5, before Layer 6. A polish pass plus gated distribution (ADR 0009):
- **App icon + naming pass** — real icon (menu bar / Dock / DMG), About box, window titles
- **Sparkle 2 auto-update** — one-click "Restart to update" (Figma/Claude style); appcast on
  GitHub Releases, fed by the existing `v*`-tag workflow
- **Feedback channel** — "Report a Bug…" menu item, prefilled with app + macOS version
- **Crash reporting** — tool TBD at build time (Sentry or similar)
- **Gated beta links** — `apps/web` route serving unique one-time download links per friend,
  with download tracking; gates the download, not the app (license keys are a public-launch
  problem, not a beta problem)

Layers 6–7 then reach friends automatically via Sparkle.

### Layer 6 · Capture modes
Window capture (hover-highlight pick), user-facing full-screen hotkey,
repeat-previous-area, instant-copy-to-clipboard path (skips the editor).
Out: timed capture, multi-display overlay, scrolling capture (see Layer 9).

### Layer 7 · OCR
Local text recognition via the Vision framework. Two entry points:
- dedicated capture mode — hotkey → region select → recognized text straight to the clipboard, no editor;
- "Copy Text" action inside the Temporary Editor for the current capture.

### Layer 8 · Video (multi-sub-layer track)
Public release only when the whole track is complete — users see a finished
recording experience, but each sub-layer is independently runnable and dogfooded
per ADR 0001 discipline:
- **V1** — record region/window → MP4 (ScreenCaptureKit), stop from menu bar
- **V2** — microphone + system audio
- **V3** — trim editor
- **V4** — GIF export
- **V5** — webcam overlay

### Layer 9 · Scrolling capture
Real scroll-and-stitch (auto-scroll + frame stitching), the Shottr/CleanShot approach.
The WKWebView full-page re-render shortcut was investigated and rejected: it loses
the logged-in session, which is exactly where the Technical Specialist works
(dashboards, admin panels, Jira). Ordering vs Layer 10 is swappable if priorities shift.

### Layer 10 · AI layer
ADR 0001's original Layer 5: auto-hide secrets (local AI redaction) and
describe-screenshot → LLM-ready context. Deliberately sequenced after video —
its value depends on local model quality and is easier to design with real users.

## Distribution

Direct notarized DMG is the primary channel; the app is not sandboxed and the Mac App Store
is not planned as primary (the CGEventTap hotkey and Layer 9 scrolling capture conflict with
the sandbox) — see ADR 0009.

## Parked (no layer allocated)

- Screenshot history / library — contradicts the one-capture Temporary Editor model;
  idea on file: surface via a toolbar control later
- Timed capture, true multi-display overlay
- Freehand pen, eraser
- Cloud upload / share links
