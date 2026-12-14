# Znimok

Znimok is an indie macOS screenshot app for preparing screenshots to share, sold on the Mac App Store with a companion website.

## Product & Audience

**Technical Specialist**:
The primary user: someone who regularly shares screenshots of technical work through chats, tickets, documentation or AI tools — engineers, QA, support, founders, product operators.
_Avoid_: Power user, casual screenshot user

**Share Preparation**:
The core job of the editor: making a captured screenshot ready to send by explaining the important areas and hiding sensitive information.
_Avoid_: Image editing, design editing, creative workspace

**Menu Bar Utility**:
Znimok's shape as an app: it lives in the menu bar with global capture shortcuts and no persistent main window, showing a Dock icon only while a window is open.
_Avoid_: Dock-first app, persistent main window

**Internal Devtools**:
Developer-only controls, opened from a debug-only button, for inspecting and forcing app and editor state during development. Never present in release builds.
_Avoid_: User settings, public debug UI

## Capture

**Region Capture**:
Capturing a user-selected rectangle of the **active display** — the display containing the mouse cursor when the capture starts.
_Avoid_: Multi-screen capture

**Capture Overlay**:
The full-display selection surface shown between triggering a capture and taking it: a live (not frozen) screen with crosshair guides, a selection rectangle, a size badge and a dim outside the selection. None of it appears in the captured image.
_Avoid_: Freeze-frame overlay, persistent selection window

**Capture-to-Editor Flow**:
The default workflow: every capture opens in the **Temporary Editor** before anything is exported.
_Avoid_: Instant copy, floating preview workflow

**Onboarding**:
The guided first-run window that opens at first launch: Welcome, the Screen Recording step, the **Shortcut Choice** and the **Key Test**, then Ready. A capture while Screen Recording is missing reopens it at the Screen Recording step.
_Avoid_: Permission Setup, marketing tour, feature tour

## Editor

**Temporary Editor**:
The short-lived, centered window for the current screenshot. There is at most one; closing it discards the screenshot, and a new capture replaces it only once that capture succeeds.
_Avoid_: Workspace, project, document, screenshot library

**Editor Header**:
The editor's single toolbar row, holding the window controls, the **Tools**, the **Contextual Modifiers** slot, zoom, **Edit History** buttons and **Export** actions.
_Avoid_: Sidebar, properties panel, multi-row toolbar

**Contextual Modifiers**:
The single header slot whose style controls swap to match the active **Tool** or the selected annotation; it is empty when nothing is there to act on.
_Avoid_: Inspector, floating palette, properties panel

**Color Swatches**:
The compact set of preset colors offered by every color control.
_Avoid_: Color picker, hex input

**Session Style Defaults**:
The per-tool styles new annotations adopt, set by the last style the user picked during the current app session.
_Avoid_: Persistent default styles, global color

**Default Annotation Style**:
The styles annotations start with before the user picks any: high-visibility orange-red, medium stroke, medium text, strong pixelation.
_Avoid_: Low-contrast defaults

**Edit History**:
The undo/redo timeline of a screenshot's edits, exposed as visible header buttons as well as shortcuts.
_Avoid_: Hidden history, undo-only editor

**Basic Zoom**:
The editor's zoom: in, out, fit and 100%, where **100%** means one image pixel per device pixel. The editor always opens at fit.
_Avoid_: Minimap, zoom panel, 100% meaning view points

**Crop**:
The single, non-destructive framing rectangle over the full screenshot that bounds what the canvas shows and what is exported; nothing outside it is deleted. The Crop tool does not stay active after use, and entering it clears the selection.
_Avoid_: Destructive crop, pixel deletion, multiple crop rects

## Annotations

**Tool**:
A header mode for creating or manipulating annotations: Select, Arrow, Line, Rectangle, Ellipse, Text, Number Marker, Freehand, Redaction and Crop. A tool stays active after use until the user switches, and switching keeps the selection; Crop is the exception on both counts.
_Avoid_: Brush, mode

**Editable Annotation**:
An object drawn over the screenshot that stays selectable, movable, deletable and adjustable until export flattens it into the image.
_Avoid_: Flattened drawing, paint-only annotation

**Stacking Order**:
The implicit front-to-back order of annotations — creation order — that drawing, hit-testing and export follow, except for the **Redaction Band**.
_Avoid_: Layer, layers panel, z-order controls

**Arrow**:
A straight stroke annotation with a head at its end point and two adjustable endpoints.
_Avoid_: Pointer, arrowhead styles

**Line**:
An **Arrow** without a head.
_Avoid_: Polyline, freehand

**Rectangle**:
A box annotation with a stroke and an optional **Rectangle Fill**.

**Ellipse**:
An ellipse inscribed in its bounding box, carrying the same stroke and fill as a **Rectangle** and resized like one.
_Avoid_: Circle tool

**Rectangle Fill**:
The optional solid fill of a **Rectangle** or **Ellipse**: None or one of the **Color Swatches**.
_Avoid_: Opacity, gradient, fill system

**Text**:
An editable text label annotation with a color and a discrete size.
_Avoid_: Text box, text background plate

**Number Marker**:
A filled circular badge with a sequential digit, placed by a single click. Its number is derived from creation order and always reads 1…N with no gaps.
_Avoid_: Manual numbering, step badge, counter

**Freehand**:
A smoothed stroke annotation drawn by dragging; it is removed as a whole, never erased in part.
_Avoid_: Pen, eraser, highlighter

## Redaction

**Manual Redaction**:
The privacy annotation the user drags over sensitive screen content to hide it, defaulting to **Pixelate** with **Blur** as the alternative mode, at a discrete strength. It hides only screenshot pixels, never other annotations.
_Avoid_: AI redaction, pixelating annotations

**Secret Detection**:
On-device recognition of sensitive content in a screenshot (keys, tokens, emails and similar) that proposes **Manual Redactions** over it, which the user keeps or removes like any other. Nothing leaves the Mac.
_Avoid_: Auto-hide, AI redaction, auto-redaction

**Custom Secret Rules**:
The user's own patterns for **Secret Detection** to look for, such as a company's internal token formats, added on top of the built-in rules. Part of **Pro**.
_Avoid_: Custom regex, rule packs

**Redaction Band**:
The bottom band of the **Stacking Order** in which every redaction renders, beneath all other annotations regardless of creation order.
_Avoid_: Redaction layer

## Visual Identity

**Hand-Drawn Style**:
Znimok's visual identity: annotations render as though sketched by hand, with rough strokes and **Playpen Sans** text, so a screenshot reads as an explanation rather than a document. The editor chrome stays native.
_Avoid_: Theme, sketch mode

**Roughness**:
The deterministic wobble of a hand-drawn stroke, fixed by the annotation's identity and geometry so it never changes between redraws.
_Avoid_: Jitter, noise

**Playpen Sans**:
The handwritten font of text annotations and the website.
_Avoid_: Excalifont, Gochi Hand, system font for annotations

**Clean Style**:
The single app-wide preference that turns **Hand-Drawn Style** off, rendering crisp strokes and the system font.
_Avoid_: Per-annotation style switch, theme picker

**Backdrop**:
A frame placed behind the cropped screenshot (gradient or solid background, padding, rounded corners and a soft shadow) so it reads as share-ready. Labelled "Beautify" in the editor. Part of **Pro**.
_Avoid_: Beautify (as the term), background tool, wallpaper

## Export

**Export**:
Producing the flattened result — the screenshot within its **Crop** with every annotation and redaction burnt in — via **Copy Image**, **Auto-Save**, **Save As** or drag-out. Exporting leaves the editor open.
_Avoid_: Share sheet, document save, original-copy export

**Copy Image**:
The primary **Export**: placing the flattened result on the clipboard.
_Avoid_: Copy and close

**Auto-Save**:
The **Export** that writes a timestamped PNG straight to the configured folder without a dialog (Cmd+S).
_Avoid_: Save-and-close, filename templates

**Save As**:
The **Export** that opens the native Save panel for a one-off location (Cmd+Shift+S).
_Avoid_: Save PNG dialog as the default save

## Settings & Shortcuts

**Menu Bar Menu**:
The minimal launcher behind the menu bar icon: Take Screenshot, Settings… and Quit Znimok.
_Avoid_: Control panel, Preferences…

**Settings Window**:
The small native window holding Znimok's short, closed list of settings and its About block.
_Avoid_: Settings dashboard, Preferences, multi-pane settings

**Screenshot Shortcut**:
A global hotkey that starts a capture — area or full screen — each independently rebindable and never blank.
_Avoid_: Capture hotkey, hard-coded shortcut, disabled shortcut

**Shortcut Choice**:
The user's pick of how the **Screenshot Shortcuts** are bound: replace the macOS screenshot shortcuts, use the alternative shortcuts, or set custom ones. Offered in **Onboarding** and at the top of the Shortcuts settings.
_Avoid_: Hotkey takeover, system shortcut swap

**Key Test**:
The **Onboarding** check where pressing each chosen **Screenshot Shortcut** lights up its keys instead of starting a capture, proving the shortcut reaches Znimok.
_Avoid_: Piano test, shortcut demo

**Shortcut Recorder**:
The Settings control that records the next key combination as a **Screenshot Shortcut**. The Settings window losing focus (⌘Tab, a click in another app) cancels a recording, like Escape or a click away, and keeps the previous shortcut. While it is recording the global hotkey is off, so pressing the current **Screenshot Shortcut** is recorded instead of starting a capture; the hotkey is back on, bound to the current combo, as soon as the recording commits or cancels. While the bound shortcut is a combo macOS also uses (e.g. ⌘⇧4), Settings shows a warning and a link to Keyboard Settings; the warning persists while that combo is bound, across reopening Settings and relaunch, and goes away on Reset or a non-reserved combo.
_Avoid_: Keycode entry

## Releases & Distribution

**Layer**:
One vertical stage of the incremental rebuild, each shipped end to end and run by hand before the next begins.
_Avoid_: Annotation layer, z-layer, milestone

**MVP**:
The first complete product version: a working screenshot utility with fast capture, a compact editor, manual annotation and privacy tools, and copy/save export, without AI.
_Avoid_: AI MVP, web MVP

**Friends Release**:
The invite-only first phase of the beta: a handful of technical friends, invited personally, testing the first TestFlight builds. They are the cohort that gets Pro for life at **Public Launch**.
_Avoid_: Public launch, marketing push

**TestFlight Beta**:
The wider pre-launch beta that follows the **Friends Release**, open to anyone who joins through the public TestFlight link. Its testers vote on the price.
_Avoid_: Beta (alone), Friends Release

**Public Launch**:
The first release on the Mac App Store, open to anyone, with Pro sold in-app.
_Avoid_: Friends Release, beta

**Pro**:
The single one-time in-app purchase that adds tools for screenshots going somewhere that matters, on top of a free app that is complete for capturing, annotating, redacting and exporting. Paid once, kept forever, never a subscription. A feature never moves from free into Pro.
_Avoid_: Subscription, Premium, licence, Pro bundle

**Auto-Update**:
New versions reaching the user without a manual download: through the Mac App Store, or TestFlight for testers. Znimok has no updater of its own.
_Avoid_: Forced restart, update nag

**Crash Reporting**:
Anonymous crash diagnostics sent automatically unless the user opts out; never including screenshot content.
_Avoid_: Analytics, telemetry

**Bug Report**:
User-initiated feedback that opens a pre-filled issue in the project's issue tracker.
_Avoid_: Feedback email, in-app bug dashboard
