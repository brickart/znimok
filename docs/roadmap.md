# Znymok Roadmap

Locked 2026-06-12 (grill session), **re-sequenced 2026-10-02** (grill session) when the product
concept changed: Znymok's annotations become **hand-drawn**, Excalidraw-style. Supersedes the layer
list in ADR 0001 beyond Layer 4 — the rebuild process (vertical, independently runnable layers with
pure cores) is unchanged.

**Status:** Layers 1–5 are merged. The Friends Release is in flight (#63), blocked on the app icon
(#67) and the DMG cut (#70).

## The concept, in one line

A fast native macOS screenshot tool whose annotations look hand-drawn — Excalidraw for screenshots —
with local AI (hide secrets, describe-for-LLM) as the long-term differentiator.

"Playful" is what people **notice** in the demo; AI is what we **say**. See `vision.md`.

## Sequence

### Now · Excalidraw Identity
The concept change, and the smallest piece of work left on the list. The app catches up to the
brand `apps/web` already ships.

- **Rough-stroke rendering** for Arrow, Line, Rectangle, Ellipse. Roughness seed is derived from
  `Annotation.ID` (stable across redraw, zoom, undo/redo); amplitude is defined in **image pixels**
  so the canvas preview and the export match — the same rule ADR 0007/0008 forced on redaction.
- **Stays crisp:** Redaction (it's a pixelate filter), the Crop frame, selection outlines and
  resize handles. A wobbly handle reads as a bug, not as charm.
- **Editor chrome stays native.** The playful signal lives in the *output* users paste, which is
  the only thing their audience sees.
- **Playpen Sans** (OFL-1.1, TypeTogether) for text annotations, replacing the system font — and
  replacing Gochi Hand on the web, so product and marketing speak in one hand. Chosen over
  Excalifont on measured grounds: 0.537em vs 0.390em x-height (38% more legible at annotation
  sizes), 160 vs 114 Cyrillic glyphs with full Ukrainian `і ї є ґ`, a `wght` 100–800 axis where
  Excalifont has one weight, and a `calt`-driven 7-alternates-per-character shuffler that Core Text
  applies by default — contextual, not `rand`, so letterforms vary without re-jittering on redraw.
- **Freehand tool** — new `Annotation.Shape` case, Catmull-Rom smoothing applied *before* roughening,
  bounding-box resize. The eraser and highlighter stay cut.
- **Clean Style** — one app-level preference, defaulting to playful, for users pasting into
  customer-facing tickets.

### Next · App icon (#67)
Unblocked by the decision above: an icon can't be designed for an identity that hasn't been settled.
A placeholder mark is enough for a beta — a generic icon is the loudest "unfinished" signal there is,
and a design task must not block proving the update pipeline.

### 🚩 Milestone · Friends Release (v0.x beta) — #63, #70
Already built: Sparkle auto-update, Sentry crash reporting with opt-out, prefilled GitHub bug report,
signed + notarized DMG, tag-triggered release workflow. Remaining: the icon, then cut the DMG and
dogfood. The gate stays real — the first Sparkle update and first crash report should not happen in
public.

### Layer 6 · Capture modes
Window capture (hover-highlight pick), user-facing full-screen hotkey, repeat-previous-area, and the
instant-copy-to-clipboard path that skips the editor. Defaults become **⌘⇧1** area, **⌘⇧2** full
screen, **⌘⇧R** repeat.

Out: timed capture, multi-display overlay, scrolling capture (Layer 9).

### Layer 6.5 · Export
Drag-and-drop out of the editor. **⌘S** auto-saves silently to a folder; **⌘⇧S** opens the native
panel for a one-off location. No filename templates, no JPEG, no 1x/2x toggle — export is already
correct at retina via ADR 0007.

### Layer 7 · OCR
Local text recognition via the Vision framework, and **free** — `apps/web` already promises
"OCR text copy" in the free tier. Two entry points: a dedicated capture mode (hotkey → region →
recognized text to the clipboard, no editor), and a "Copy Text" action in the Temporary Editor.

### 🚩 Milestone · Public launch
- **Native-shortcut takeover** — defaults move to ⌘⇧3/4/5 to replace Apple's screenshot tool.
  Deliberately *not* earlier: those are macOS symbolic hot keys handled above the `CGEventTap`
  layer `ShortcutsLive.swift` uses, so they only work once the user disables the system bindings —
  which needs the onboarding step below. Shipping them naked means a fresh install looks broken.
- **Real onboarding** — the step that explains and deep-links the system-shortcut swap. Until then
  the Permission Setup window stays the whole first-run flow (no marketing tour).
- Final app icon.

### Layer 8 · Video (multi-sub-layer track)
Public release only when the whole track is complete — users see a finished recording experience,
but each sub-layer is independently runnable and dogfooded per ADR 0001:
- **V1** — record region/window → MP4 (ScreenCaptureKit), stop from the menu bar
- **V2** — microphone + system audio
- **V3** — trim editor
- **V4** — GIF export
- **V5** — webcam overlay

### Layer 9 · Scrolling capture
Real scroll-and-stitch (auto-scroll + frame stitching), the Shottr/CleanShot approach. The WKWebView
full-page re-render shortcut was investigated and rejected: it loses the logged-in session, which is
exactly where the Technical Specialist works (dashboards, admin panels, Jira). Ordering vs Layer 10
is swappable if priorities shift.

### Layer 10 · AI layer
ADR 0001's original Layer 5: auto-hide secrets (local AI redaction) and describe-screenshot →
LLM-ready context. Sequenced after video — its value depends on local model quality and is easier to
design with real users.

## Pricing

Per the live `apps/web/components/marketing/pricing.tsx`, which is the authority:

- **Free, forever** — the whole screenshot tool, not a trial: all capture modes, every annotation
  tool, redaction, OCR, auto-updates.
- **Pro** — one bundle: AI (auto-hide secrets, local models), describe-for-LLM, video recorder +
  editor, webcam/audio, scrolling capture.
- **Price deliberately open.** One-time vs subscription is undecided and beta testers get a vote.
  That promise stays.
- **No license/feature-flag layer until there is something to sell.** One-time vs subscription
  changes the entitlement shape fundamentally, so scaffolding now builds the wrong abstraction.
  ADR 0004's feature-first layout makes a later `Licensing/Core` + `Live` additive, not a
  restructure.
- The free download stays **one click**. An email field sits beside it for Pro news, not in front
  of it — gating a free developer tool costs installs and bug reports we need more than list size.

## Distribution

Direct notarized DMG is the primary channel; the app is not sandboxed and the Mac App Store is not
planned as primary (the CGEventTap hotkey and Layer 9 scrolling capture conflict with the sandbox) —
see ADR 0009.

## Parked (no layer allocated)

- Freehand **eraser** and **highlighter** — select + delete covers whole strokes; a translucent
  rectangle fill covers highlighting. Partial-stroke erasing is a whole interaction model.
- License / feature-flag layer (see Pricing above)
- Screenshot history / library — contradicts the one-capture Temporary Editor model
- Timed capture, true multi-display overlay
- Filename templates, JPEG export, 1x/2x toggle
