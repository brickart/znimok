# Znymok — Domain Context

Znymok is an indie macOS capture app — screenshots today, screen video recording on the roadmap — distributed as a DMG. It has a companion web presence.

## Language

**MVP**:
The first public product version: a working macOS screenshot utility with fast capture, a compact editor, manual annotation/privacy tools, and copy/save export. AI execution is explicitly post-MVP.
_Avoid_: AI MVP, first AI version, web MVP

**Technical Specialist**:
The primary MVP user: a person who regularly shares screenshots of technical work through chats, Jira tickets, documentation, or AI tools. Includes engineers, QA, support, founders, product operators, and other technical collaborators.
_Avoid_: Generic power user, casual screenshot user

**Share Preparation**:
The core job of the MVP editor: making a captured screenshot ready to send by explaining important areas and hiding sensitive information. Manual blur or pixelation belongs to MVP because privacy hiding is part of preparation, not a later AI-only feature.
_Avoid_: Image editing, design editing, creative workspace

**MVP Toolset**:
The first editor tool set: select/move, arrow, rectangle, text, manual blur or pixelation, undo/redo, delete selected, copy image, and save PNG. Crop, line, ellipse, freehand pen, number markers, eraser, share menus, and AI tools are post-MVP.
_Avoid_: Full annotation suite, design toolset

**Manual Redaction**:
The MVP privacy tool users apply by dragging over sensitive screenshot regions. The toolbar may label it Blur, but the default effect is Pixelate because it communicates stronger hiding; Blur remains available as a contextual mode. Redaction strength uses discrete choices such as light, medium, and strong with strong as the default for pixelation. Redactions remain editable objects in the editor and are flattened into the copied or saved image. A redaction hides screen content, never annotations: it samples only the original screenshot pixels and renders in the Redaction Band beneath all other annotations, regardless of creation order. While dragging, the region shows the live effect rather than a placeholder outline, and the canvas preview must hide exactly what the export hides; strength is defined in image pixels so hiding power is identical across display densities.
_Avoid_: Auto-hide secrets, AI redaction, pixelating annotations

**Editable Annotation**:
An MVP annotation is an object that can be selected, moved, deleted, and minimally adjusted after creation. Text remains editable, rectangles and blur regions can be resized, arrow endpoints can be adjusted, and style modifiers apply to either the active tool or the selected object.
_Avoid_: Flattened drawing, paint-only annotation

**Edit History**:
The editor keeps undo and redo history for capture edits and exposes visible Undo and Redo buttons in the header. Keyboard shortcuts may mirror the buttons, but the buttons themselves are part of the MVP UI.
_Avoid_: Hidden history, undo-only editor

**Stacking Order**:
The implicit front-to-back order of Editable Annotations on the canvas. A newly created annotation sits on top; clicking selects the topmost annotation under the cursor; rendering and the flattened export draw annotations in this order. Stacking Order is implicit (creation order) — there is no layers panel and no bring-to-front/send-to-back controls in the MVP. One exception: redactions always render in the **Redaction Band** beneath every non-redaction annotation (within the band, creation order applies); selection still follows the normal topmost-under-cursor rule across both bands. Distinct from a build **Layer** (the vertical rebuild layers of ADR 0001); never call annotation stacking a "layer".
_Avoid_: Layers panel, layer reordering UI, calling it a "layer"

**Keyboard-First Editing**:
MVP editing should be efficient from the keyboard as well as the header. Required shortcuts include V for select/move, A for arrow, R for rectangle, T for text, B for blur or pixelate, capture cancel, editor deselect/cancel, undo, redo, delete selected annotation, copy image, save PNG, and zoom (in, out, fit, 100%).
_Avoid_: Mouse-only editor, toolbar-only workflow

**Editor Escape Behavior**:
Escape cancels the most local editor state first: in-progress drawing, text editing, or object selection. If no edit is active and nothing is selected, Escape closes the temporary editor.
_Avoid_: Escape-to-copy, immediate close while editing

**Editor Close**:
Closing the temporary editor discards the current screenshot session immediately without an unsaved-changes prompt. Znymok treats copy and save as explicit export actions, not document persistence.
_Avoid_: Unsaved changes prompt, auto-save on close

**Tool Persistence**:
After creating an annotation, the active tool remains selected so users can create repeated arrows, rectangles, text labels, or blur regions quickly. Users return to selection explicitly with the Select tool or V shortcut.
_Avoid_: Auto-return to select

**Shift Constraints**:
MVP annotations support simple Shift-key constraints: arrows can constrain to horizontal, vertical, or 45-degree angles, and rectangles can constrain to squares. Smart alignment guides and snapping are post-MVP.
_Avoid_: Smart guides, snapping system

**Capture-to-Editor Flow**:
The default MVP workflow where a region capture always opens in the compact editor before export. Instant-copy capture paths are post-MVP preferences or shortcuts, not the primary first-launch behavior.
_Avoid_: Immediate clipboard capture, floating preview workflow

**Region Capture**:
The only MVP capture mode: the user selects a rectangular screen area of at least 6 x 6 px on the active display, meaning the display containing the mouse cursor when the hotkey is pressed. Smaller selections cancel silently and leave any existing editor open; window, full-screen, timed, scrolling, previous-area, and true multi-screen capture support are post-MVP.
_Avoid_: Window capture, full-screen capture, scrolling capture, multi-screen capture

**Capture Overlay**:
The interactive region-selection surface shown between the trigger and the capture: a borderless, full-display window over the active display that grabs mouse and key input. It uses a **hybrid** visual treatment — full-screen crosshair guide lines following the pointer immediately (the affordance that the overlay is live, drawn by the overlay itself so it never depends on the window owning key-window cursor rects), and once a drag begins a selection rectangle, a live `W × H px` size badge anchored to the selection, a **1.5pt** accent border, and a **20%** dim that fades in *outside* the selection so the chosen region pops. The screen stays live (not freeze-frame); the overlay's own chrome (crosshair, badge, dim, cursor) is excluded from the shot so nothing bakes into the image. Commit is on mouse-up; a sub-threshold or zero-size drag and (Escape, resign-key) cancel silently and leave any open Capture Preview untouched.
_Avoid_: Freeze-frame overlay, persistent selection window, multi-display overlay, heavy dim

**Temporary Editor**:
The MVP editor is a centered, short-lived utility window for the current screenshot, not a workspace, project, library, or history view. It has a useful minimum size for tiny captures, a single header row, and at most one editor window open for the current capture task.
_Avoid_: Screenshot workspace, project editor, screenshot library

**Capture Preview**:
A deliberately throwaway Layer 1 window that displays the freshly captured image to prove the capture pipeline works end to end. It has no toolbar, no annotation tools, no checkerboard, and no edit history; it only shows the image plus a small pixel-dimensions and scale label for verification. It is temporary scaffolding replaced by the Temporary Editor in Layer 3 and is not part of the final MVP surface. **Retired in Layer 3 Slice 1**: the Temporary Editor takes over the post-capture display and `Capture/UI/CapturePreview*` is removed.
_Avoid_: Temporary Editor, screenshot library, preview history

**Editor Sizing**:
The editor opens centered on the active display, sized from the captured image plus header and padding, with a useful minimum around 720 x 480 pt and a maximum relative to the display. Users can resize the editor within constraints; small captures are centered on the canvas and large captures initially fit within the available window.
_Avoid_: Tiny editor window, oversized editor window

**Canvas Background**:
The editor canvas around the screenshot uses a subtle checkerboard similar to Shottr, but quieter. The background helps show screenshot bounds without dominating the captured image.
_Avoid_: Loud checkerboard, decorative background

**Basic Zoom**:
The MVP editor shows zoom percentage in the header and supports basic zoom controls: zoom in, zoom out, fit, and 100%. **100% is pixel-perfect** — one image pixel maps to one device pixel, so the screenshot appears exactly as it did on screen at capture time (a full-screen capture at 100% slightly overflows the editor and is panned; at fit it reads ~90%). Minimum zoom is the scale the editor opened at (fit for large captures, 100% for small ones); panning is plain scrolling whenever the image overflows. The editor always opens at fit; zoom is never remembered across sessions. Complex viewport tools such as minimaps and zoom panels are post-MVP.
_Avoid_: Minimap, complex zoom panel, 100% meaning view points

**Editor Header**:
The single-row editor header contains macOS traffic lights, the application name, MVP editing tools, contextual modifiers, and export actions. Tools and actions live in the header rather than sidebars or persistent panels.
_Avoid_: Sidebar tools, properties panel, multi-row toolbar

**Contextual Modifiers**:
Tool settings appear inline in a single fixed header slot whose contents swap with the active tool or selected object: Arrow shows color and stroke width; Rectangle shows stroke color, fill (None plus swatches), and stroke width; Text shows color and size; Redaction shows mode and strength. With the Select tool and an object selected, the slot shows that object's tool modifiers; with nothing selected, the slot is empty so controls always visibly act on something. Stroke width is one control shared by Arrow and Rectangle; there are no arrowhead styles and no text background plate in MVP. Compact controls or popovers only — no side panel or floating properties palette.
_Avoid_: Permanent inspector, floating modifier palette, stale modifiers editing hidden defaults

**Color Swatches**:
MVP color controls use compact preset swatches in a header popover rather than arbitrary RGB, hex, or full system color pickers. Rectangle fill includes a none option.
_Avoid_: Full color picker, hex input

**Session Style Defaults**:
Style choices such as arrow color, rectangle stroke, text size, and redaction strength update the active tool defaults for the current app session — last-used style wins, whether the choice was made with the tool active or applied to a selected object. Each tool keeps its own defaults; there is no shared global color. Style edits to a selected object are recorded in Edit History, but undo reverts the object only — the session default stays at the last style the user actively picked. Persistent style preferences are post-MVP.
_Avoid_: Persistent default styles, one-object-only styles, undo rewinding tool defaults

**Default Annotation Style**:
MVP annotations default to a high-visibility orange-red color, a readable medium stroke, simple rectangle fill support, readable medium text, and medium-to-strong pixelation for redaction. Stroke width uses a small set of discrete choices from ultra-thin to wide, and text size uses simple choices such as small, medium, and large instead of numeric inputs.
Superseded in part by **Hand-Drawn Style**: the orange-red, discrete widths and discrete text sizes all stand, but strokes render rough and text renders in Playpen Sans unless **Clean Style** is on.
_Avoid_: Numeric stroke input, numeric text size input, low-contrast defaults

**Rectangle Fill**:
Rectangle annotations support a simple fill option in MVP so the compact header modifier design can handle both stroke and background color choices. Fill remains lightweight and should not become a full opacity or style system.
_Avoid_: Advanced fill controls, opacity panel

**Editor Replacement**:
When a screenshot hotkey is pressed while an editor is open, Znymok starts a new capture and replaces the existing editor only after the new region is successfully captured. If the new capture is cancelled, the existing editor remains.
_Avoid_: Multiple editor windows, discard-on-hotkey

**MVP Export**:
The MVP export actions are Copy Image and Save PNG. Copy Image is the primary export path, always copies the full edited screenshot result with annotations and redactions flattened, and leaves the editor open with subtle confirmation instead of closing the window. Save PNG also leaves the editor open with subtle success feedback; exported output includes only the screenshot bounds and never includes the editor checkerboard, padding, or chrome.
Extended by **Auto-Save** and drag-out (Layer 6.5); drag-out is no longer excluded.
_Avoid_: Share sheet, export formats, screenshot library, original-copy export

**Menu Bar Utility**:
Znymok MVP lives primarily as a macOS menu bar utility with global screenshot access and no persistent main app window. Dock presence is only desired while an editor window is open, if macOS behavior supports that cleanly.
_Avoid_: Dock-first app, persistent main window

**Menu Bar Menu**:
The menu bar menu stays a minimal launcher: Take Screenshot, Settings…, and Quit Znymok. It is not a control panel — update checks, bug reporting, and preferences live behind the Settings Window, never as menu items. The settings item uses the macOS 13+ label "Settings…" with the standard ⌘, key equivalent. (Formerly "MVP Menu"; renamed in the Friends Release as the app outgrew MVP scope.)
_Avoid_: Settings-heavy menu, export preferences, AI settings, "Preferences…" as the UI label, Check-for-Updates or Report-a-Bug as menu items

**Settings Window**:
The tiny native settings window (user-facing label "Settings", opened from the Menu Bar Menu). Its MVP form held only a global shortcut recorder, launch-at-login if easy, and an About block (app name + version). The Friends Release adds, in the same window: a "Check for Updates…" action and a "Report a Bug…" action in the About block, plus a "Send crash reports" opt-out toggle. It stays a small, focused window, not a dashboard — appearance, default styles, export folders, AI settings, history settings, and advanced capture options remain out. (Formerly "MVP Preferences".)
Two more follow, and no others: the **Clean Style** toggle (Friends Release) and the **Auto-Save** folder (Layer 6.5). Appearance, default styles, AI settings, history settings and advanced capture options remain out.
_Avoid_: Settings dashboard, advanced preferences, multi-pane settings, per-tool style preferences

**Screenshot Shortcut**:
The global capture hotkey. The MVP default is Cmd+Shift+1; it is configurable through the Shortcut Recorder in Settings and persists across launches. A change takes effect immediately (no relaunch, no Apply button). The shortcut is always set to a valid combo — it can be reset to the default but never cleared or disabled (the menu's Take Screenshot is the always-available fallback). Final public defaults can be revisited before distribution if conflicts appear.
Layer 6 grows this to three shortcuts — **Cmd+Shift+1** area, **Cmd+Shift+2** full screen, **Cmd+Shift+R** repeat — each independently rebindable under the same rules. At public launch the defaults move to **Cmd+Shift+3/4/5** to displace Apple's screenshot tool; this is deliberately *not* earlier, because those are macOS symbolic hot keys handled above the `CGEventTap` layer `ShortcutsLive` uses, so they only fire once the user disables the system bindings — which requires the onboarding step that explains it.
_Avoid_: Hard-coded shortcut, blank/disabled shortcut, shipping Cmd+Shift+3/4/5 defaults without the onboarding swap

**Shortcut Recorder**:
The Settings control for changing the Screenshot Shortcut. Clicking it captures the next key press. A valid shortcut requires a qualifying modifier (Cmd, Control, or Option); Shift alone does not qualify but Shift alongside another modifier does, and bare keys are rejected with an inline hint. Reserved macOS combos (the system screenshot and Spaces shortcuts) are **not** blocked — they are accepted with a non-blocking warning explaining that macOS also uses the combo, plus a one-click deep link to the system Keyboard Shortcuts pane where the user can turn the system one off (Znymok cannot toggle it programmatically). Escape cancels a recording in progress and keeps the previous shortcut. Function keys and arbitrary other-app conflict detection are out of MVP.
_Avoid_: Hard denylist of reserved combos, numeric keycode entry, OK/Cancel apply step

**Friends Release**:
The first gated beta (v0.x), shipped to a handful of technical friends after Layer 5 and before Layer 6. Its purpose is real bug and usability feedback before public launch — and proving the distribution and update plumbing while the audience is forgiving — not marketing reach. Scope: app icon and naming polish, Auto-Update, Crash Reporting, Bug Report, and a single notarized-DMG download link. Per-friend gating, download tracking, and license keys are public-launch concerns, deliberately out of the beta.
_Avoid_: Public launch, marketing push, license keys, per-friend download tracking, an in-app admin center

**Auto-Update**:
Znymok keeps itself current without the user managing downloads: it checks for new versions in the background (on launch and about daily), downloads them silently, then offers a single unobtrusive "Restart to update" action — never interrupting an in-progress capture or replacing the app mid-session. The update feed is served from a Znymok-owned URL so it stays stable for the life of the app (the DMG itself is hosted on GitHub Releases). The user can keep using the current version and update on their own schedule. Introduced in the Friends Release.
_Avoid_: Manual re-download, forced restart, blocking "update available" nag, silent self-replacement mid-session

**Crash Reporting**:
Znymok sends anonymous crash diagnostics so the developer learns about failures a user would never bother to report. It is on by default with a visible opt-out toggle in the Settings Window, sends no personally identifying information, and never includes screenshot pixels or captured-image content — a crash report is a stack trace, not your screen. Honors the same privacy stance as Manual Redaction. Introduced in the Friends Release.
_Avoid_: Silent undisclosed telemetry, product analytics, uploading captured images, no opt-out

**Bug Report**:
The user-initiated feedback path: a "Report a Bug…" action in the Settings Window opens a report pre-filled with app version and macOS version directly in the project's issue tracker (GitHub Issues), so a friend's report arrives already actionable and triaged rather than as loose email the developer must re-file. Introduced in the Friends Release.
_Avoid_: Custom in-app bug dashboard, unstructured email-only feedback, an admin center duplicating the issue tracker

**Permission Setup**:
The MVP first-run flow is a focused permission setup window, not a broad onboarding tour. It appears only when required permissions are missing, uses a visual placeholder for a future product or marketing screenshot, and shows clear permission rows for required macOS permissions such as Screen Recording and any shortcut/accessibility permission the implementation needs.
_Avoid_: Marketing onboarding, silent permission failure

**Permission Completion**:
When all required permissions are granted, the permission setup window shows a completed state and then closes automatically after about 1.2-1.5 seconds. Completed rows show filled checks, the title changes to a ready state such as "Znymok is ready", and an available Done action closes immediately. If the user closes the window before granting permissions, Znymok remains in the menu bar and shows the setup window again when capture is requested.
_Avoid_: Permission nagging, abrupt close

**Internal Devtools**:
Developer-only controls required for MVP development and acceptance, used to inspect and force window states during development. Permission devtools can toggle permission row states; editor devtools can inspect annotation data, selected object state, history stack depth, and export metadata. Internal Devtools open from a small debug-only button in the bottom-right corner and appear as a dialog; they are not part of the end-user MVP surface and must not appear in release builds.
_Avoid_: User settings, public debug UI

**Save PNG**:
The secondary MVP export path that opens the native macOS Save panel with a timestamped default PNG filename such as "Znymok 2026-05-27 14.32.08.png". Superseded by **Auto-Save** in Layer 6.5: the panel moves to Cmd+Shift+S and plain Cmd+S saves silently. Export preferences (filename templates, JPEG, 1x/2x) stay out permanently.
_Avoid_: Filename templates, JPEG export, 1x/2x toggle, export preference panel

**Crop**:
The non-destructive editor framing tool (Layer 5, "Editor Depth"). Crop stores a single crop rectangle over the untouched full screenshot rather than cutting pixels: the full image stays resident (so Manual Redaction still samples the true original, ADR 0008), and the crop only bounds what the canvas shows and what Copy/Save export. Annotations keep their original image-pixel coordinates and are merely clipped to the frame for display and export — nothing is culled, so widening the frame later reveals hidden content again. Crop is a tool with one re-openable dimmed frame (resize handles plus a draggable interior, margins dimmed like the Capture Overlay); Enter or switching tools commits, Escape reverts the in-progress frame, and a Reset returns the frame to the full image. The header modifier slot shows a live `W × H px` readout. There is one crop rect at a time, it is fully undoable on the shared Edit History timeline, and committing or undoing a crop re-fits the viewport. While the Crop tool is active the canvas reveals the full image so the frame can be dragged back out; every other tool shows only the cropped region, which is also the only thing Basic Zoom fits and pans.
_Avoid_: Destructive crop, pixel deletion, per-drag crop annotations, multiple crop rects, aspect-ratio presets, culling off-frame annotations

**Line**:
A Layer 5 stroke annotation: a straight segment from start to end, identical to the Arrow but with no head. It shares the stroke color and the single stroke-width control with Arrow, Rectangle, and Ellipse; Shift snaps it to horizontal, vertical, or 45°; and it is grabbed along its segment like an arrow, with independently adjustable endpoints.
_Avoid_: Arrowhead, multi-segment polyline, freehand

**Ellipse**:
A Layer 5 area annotation: an ellipse inscribed in its bounding rectangle, carrying the same modifier set as Rectangle — stroke color, Rectangle Fill (None plus swatches), and stroke width. Shift constrains it to a circle, and it is selected and resized by its bounding box exactly like a rectangle (no precise on-curve-only hit area).
_Avoid_: On-curve-only hit testing, separate ellipse fill system

**Number Marker**:
A Layer 5 callout badge: a filled circle containing a sequential digit, placed by a single click (never a drag) at a point. Numbers are **derived from creation order** and always read 1…N with no gaps — deleting a marker auto-renumbers the rest, and there is no manual number editing or reordering in this layer. Size is a discrete Small/Medium/Large choice with no drag-resize; the modifier slot shows a fill color swatch and the size, the digit color is derived for contrast, and there is no stroke. Selecting the tool previews a ghost badge at the cursor showing the next number to be placed. Defaults to the orange-red Default Annotation Style with a white digit at medium size.
_Avoid_: Manual numbering, gap numbering, drag-to-size badge, stroke-only/outline badge

**Hand-Drawn Style**:
The product's visual identity, decided 2026-10-02: annotations render as though sketched by hand — Excalidraw-style — because a sketched screenshot reads as an *explanation* rather than a document. Rough strokes apply to Arrow, Line, Rectangle, Ellipse and Freehand; text renders in **Playpen Sans**. Roughness is deterministic, seeded from the `Annotation.ID` so a shape looks identical across every redraw, zoom change and undo/redo — never re-rolled at draw time. Roughness also survives moving a shape: the wobble travels with it unchanged, and resizing deforms it smoothly rather than re-rolling it (ADR 0012). Amplitude is defined in **image pixels**, like redaction strength (ADR 0007, ADR 0008), so the canvas preview and the flattened export match exactly. Roughness is paint only: hit-testing and selection (the grab band, bounding boxes, selection outlines, resize handles and **Shift Constraints**) use the shape's ideal stored geometry, so a rough stroke may spill slightly past its selection outline. Deliberately *excluded*: Redaction (a pixelate filter has no stroke), the Crop frame, selection outlines and resize handles — a wobbly handle reads as a bug, not as charm. Editor chrome stays native AppKit; the playful signal lives in the exported image, which is the only part the audience sees.
_Avoid_: Jittering on redraw, roughness in canvas points, rough selection handles, hand-drawn editor chrome, calling it a theme

**Playpen Sans**:
The handwritten font for text annotations and the marketing site, replacing both the system font in the editor and Gochi Hand on the web so product and marketing speak in one hand. OFL-1.1 (TypeTogether), bundled in the app and served via Google Fonts on the web. Chosen over Excalifont on measured grounds: a 0.537em x-height against 0.390em (38% more legible at the 11–15px annotations are actually read at), 160 Cyrillic glyphs against 114 with full Ukrainian `і ї є ґ`, a `wght` 100–800 axis where Excalifont has a single weight, and a `calt`-driven seven-alternates-per-character shuffler that Core Text applies by default — contextual rather than `rand`, so letterforms vary between repeats without re-rolling on redraw. The inline text field renders in the real font while typing, so a committed annotation never reflows.
_Avoid_: Excalifont, Gochi Hand in new work, system font for annotations, non-WYSIWYG text editing, marketing the dyslexia/accessibility claims (exploratory, not established)

**Clean Style**:
The single app-level preference that turns **Hand-Drawn Style** off, rendering crisp strokes and the system UI font (the text annotations' pre-**Playpen Sans** look) for users pasting into customer-facing tickets. It ships in the Friends Release. It is one global toggle, defaulting to hand-drawn — deliberately *not* a per-annotation modifier, because mixed rough and crisp shapes in one screenshot read as a mistake rather than a choice, and because the Contextual Modifiers slot stays tight.
_Avoid_: Per-annotation style switch, per-tool clean/rough choice, a theme picker, defaulting to clean

**Freehand**:
A stroke annotation drawn by dragging: the sampled points are smoothed with Catmull-Rom interpolation **before** roughness is applied, so hand tremor and stylistic jitter never compound into mush. Points are stored in image-pixel space (ADR 0007) like every other annotation. It is an Editable Annotation with bounding-box resize that scales every point; there is no point-level editing. Freehand does **not** bring back the eraser — select + delete removes a whole stroke and undo covers the redraw case, whereas partial-stroke erasing is an entire interaction model.
_Avoid_: Eraser, partial-stroke erasing, point-level editing, raw unsmoothed points, highlighter

**Auto-Save**:
The Layer 6.5 primary save path: **Cmd+S** writes a timestamped PNG straight to a configured folder (default `~/Desktop`) with no dialog, and **Cmd+Shift+S** opens the native Save panel for a one-off location. Both leave the editor open with subtle feedback, like Copy Image. The folder is one of only two settings Layer 6.5 adds; there is no setting that changes what Cmd+S does, because that is the first step toward the settings dashboard this window exists to avoid.
_Avoid_: A preference choosing Cmd+S behavior, filename templates, format choice, save-and-close

## Monorepo layout

```
apps/
  web/      Next.js web app (TypeScript, deployed to Vercel)
  macos/    Native macOS app (Swift/SwiftUI, distributed as DMG)
packages/
  types/    Shared TypeScript types (web only for now)
scripts/
  build-dmg.sh   Builds, notarizes, and packages the macOS app
```

## apps/web

- Next.js App Router, Tailwind CSS 4, TypeScript 5
- Deployed to Vercel via Turborepo remote cache

## apps/macos

- Swift 5 / SwiftUI, macOS 14+ deployment target (built against the latest SDK; Apple Intelligence features are gated to macOS 26+ via `if #available`)
- App target: **Znymok** (scheme: `Znymok`); unit-test target: **ZnymokTests** (`znymokTests/`)
- Bundle ID: `com.znymok.app`
- Runs as a menu bar utility (`LSUIElement`; `.accessory` at rest, Dock icon only while a window is open). The menu-bar icon is an AppKit `NSStatusItem`, not SwiftUI `MenuBarExtra`; if it vanishes after a build, it's the macOS bundle-id icon cache — see ADR 0006 for the reset protocol
- Source is organized **feature-first** — each feature owns a pure `Core/`, a thin `Live/` shell, and `UI/`, with `App/` as the composition root and `Shared/` for cross-cutting code. See ADR 0004.
- Built and notarized by `scripts/build-dmg.sh`; released via `.github/workflows/macos-release.yml` on `v*` tags

## Shared code

`packages/types` is TypeScript-only. The macOS app mirrors API shapes manually using Swift `Codable` structs. No shared contract layer yet.
