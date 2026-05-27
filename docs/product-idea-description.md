Application Description: Native-feeling macOS Screenshot App with Shottr-like MVP and AI Extensions

## 1. Product Concept

We are building a macOS screenshot application.

The MVP should feel very close to the experience of Shottr and the native macOS Screenshot app. The app should not feel like a heavy image editor, design tool, or workspace. It should feel like a small, fast, precise macOS utility that users can open with a hotkey, capture part of the screen, quickly annotate it, hide private information, and copy or save the result.

The first product goal is to recreate the core Shottr-like workflow:

Hotkey → native-feeling capture → compact editor → annotate → blur/hide → copy/save.

The second product goal is to add AI features on top of this workflow:

1. Automatically hide sensitive information in screenshots.
2. Locally describe what is happening in the screenshot so users can send a compact text summary to paid LLMs instead of sending the full image.

The app should be built for people who use screenshots constantly:
- software engineers
- designers
- founders
- product managers
- support teams
- QA engineers
- technical writers
- people who work with ChatGPT, Claude, Cursor, Codex, or other LLM tools

The app should be fast, minimal, privacy-first, and native-feeling.

---

## 2. Core Positioning

The product is a:

"Shottr-like screenshot editor for macOS, enhanced with local AI for privacy and LLM workflows."

Alternative positioning:

"A fast macOS screenshot editor that helps you annotate, hide secrets, and turn screenshots into AI-ready context."

The MVP should not try to be a completely original screenshot product. Users already understand the capture and editing pattern from native macOS Screenshot and Shottr. The product should follow that familiar pattern first, then differentiate through AI features.

---

## 3. Main User Flow

The ideal flow:

1. User presses a global shortcut.
2. The screen enters capture mode.
3. The previously active app visually remains active.
4. User selects a screen region.
5. Screenshot opens instantly in a compact editor.
6. User adds arrows, text, boxes, blur, or crop.
7. User optionally clicks AI tools:
   - Auto-hide secrets.
   - Describe screenshot.
8. User copies the final image, saves it, or shares it.

The full workflow should feel extremely fast.

The user should not feel like they are “opening an app.” They should feel like they are using a system-level screenshot tool.

---

## 4. Capture Experience

The capture experience should feel like native macOS Screenshot and Shottr.

Expected user perception:

- The app does not visually steal focus.
- The currently active app/window still feels active underneath.
- The capture overlay feels like a system utility, not like a normal app window.
- The screen becomes slightly dimmed.
- The cursor changes into a precise selection cursor.
- User drags to select a rectangular region.
- The selected area remains visually clear.
- The area outside the selection is dimmed.
- While dragging, the app can show the selected region size, for example “1280 × 720”.
- Releasing the mouse captures the selected region.
- Pressing Escape cancels capture.
- The capture phase should feel instant and clean.

The capture phase should not have branding-heavy UI. It should be almost invisible.

The main feeling:

“I press the shortcut, select an area, and immediately get an editable screenshot.”

Important capture qualities:

- Very low latency.
- Precise region selection.
- Clean dimming.
- Smooth drag behavior.
- Correct multi-monitor behavior.
- Retina-quality image output.
- No ugly transition from capture to editor.
- No feeling that another app suddenly opened and stole attention.

The capture phase is the most important part of the product quality. If this part feels bad, the entire app feels cheap.

---

## 5. Editor Concept

After capture, the screenshot should open in a compact editor window.

The editor should feel inspired by Shottr:

- Lightweight.
- Focused.
- Utility-like.
- No heavy sidebars.
- No complex layer system visible to the user.
- No Figma-like or Photoshop-like workspace.
- The screenshot is the main content.
- Tools are available in a compact top toolbar.
- The user can complete common edits in a few seconds.

The editor should feel temporary. It is not a project workspace. It is a quick preparation surface for a screenshot.

The editor should answer one question:

“What do I need to do to this screenshot before sending it?”

Common answers:
- point at something
- highlight something
- explain something with text
- crop it
- hide private information
- copy it
- save it
- generate AI-readable context

---

## 6. Editor Window Layout

The editor window should have a simple structure:

1. Top header / toolbar.
2. Screenshot canvas.
3. Optional small status or export area, but not required for MVP.

The window should be visually compact and native-feeling.

The screenshot should take most of the space. The UI around it should be minimal.

There should be no permanent left sidebar in the MVP.

There should be no permanent right properties panel in the MVP.

Tool settings should appear:
- directly in the toolbar,
- in small popovers,
- or in compact floating controls near the selected object.

The editor should not look like a web dashboard.

---

## 7. Header / Toolbar Design

The header is one of the most important UI parts.

It should feel like a compact macOS utility toolbar, similar in spirit to Shottr.

Visual description:

- Horizontal toolbar at the top of the editor window.
- Minimal height.
- Native macOS feel.
- Light or subtly translucent background.
- Small icon buttons.
- Low visual noise.
- Tight but comfortable spacing.
- Tools grouped into logical clusters.
- Active tool has a subtle selected state.
- Hover state should be soft and macOS-like.
- Icons should be simple, clean, and recognizable.
- The toolbar should not use large colorful web-style buttons.
- The toolbar should not dominate the image.
- The screenshot should remain the visual hero.

The toolbar should feel like a professional utility, not like a SaaS dashboard.

Suggested toolbar grouping:

### Left Area

This area may include:
- macOS traffic-light window controls.
- Optional small app icon or product name.
- Optional close/back control if needed.

The left side should stay minimal. It should not contain navigation or complex menus.

### Main Annotation Tools

The central area should contain the most used editing tools:

- Select / move
- Crop
- Arrow
- Line
- Rectangle
- Ellipse
- Freehand pen
- Text
- Blur / pixelate
- Eraser / remove
- Number marker / step marker

These should be icon-first. Labels are not necessary for every button, but tooltips should exist.

Tool behavior should be very direct:
- Click Arrow → drag on screenshot → arrow appears.
- Click Text → click on screenshot → type.
- Click Blur → drag area → area becomes blurred.
- Click Rectangle → drag area → rectangle appears.

The user should not need to open a menu to access basic tools.

### Style Controls

The toolbar should include compact style controls:

- Color picker / color chip.
- Stroke width.
- Fill / no fill, if relevant.
- Text size, if text tool is active.
- Blur strength, if blur tool is active.

These controls can be contextual. For example:
- When Arrow is active, show color and stroke width.
- When Text is active, show color and text size.
- When Blur is active, show blur strength and blur/pixelate mode.

The default editor should not show too many controls at once.

### AI Tools Group

The toolbar should reserve a visually distinct but still compact group for AI tools.

AI tools:

- Auto-hide secrets
- Describe screenshot
- Copy AI description

These should not visually overpower basic annotation tools.

The AI group should feel like an enhancement to the screenshot workflow, not the main product surface.

Possible visual treatment:
- Small spark/AI icon.
- Separated from manual tools by a divider.
- Not too colorful.
- Clear tooltip text.

### Export Group

The right side of the toolbar should contain final actions:

- Copy image
- Save
- Share/export
- Optional more menu

The most important final action is Copy.

A screenshot utility should make copying extremely fast.

Recommended export priority:
1. Copy to clipboard.
2. Save as PNG.
3. Share/export later.

The export buttons should be clear but not visually huge.

---

## 8. Toolbar Personality

The toolbar should communicate:

“This app is fast, sharp, and made for daily work.”

It should not communicate:

“This is a complex creative editor.”
“This is a heavy AI app.”
“This is a web product wrapped in macOS.”
“This is a dashboard.”

The ideal feeling is:

- compact
- professional
- precise
- slightly technical
- native
- calm
- fast

---

## 9. Canvas Behavior

The screenshot canvas is the main workspace.

Expected behavior:

- The captured image appears immediately.
- The image is centered in the editor.
- The user can draw directly on top of it.
- The user can select and move annotations.
- Annotations should have simple resize/edit handles.
- The user can delete selected annotations.
- Undo/redo should work.
- The image should maintain sharpness.
- Retina screenshots should look crisp.
- The editor should avoid unnecessary visual decorations around the screenshot.

The canvas should support common screenshot editing patterns:

- Draw an arrow to point at an issue.
- Draw a rectangle around a UI element.
- Add a text note.
- Blur a token or private message.
- Crop unnecessary parts.
- Copy the final image.

The canvas should not require users to manage layers manually.

Internally, annotations can exist as objects, but the user does not need a layers panel in the MVP.

---

## 10. MVP Editing Tools

The MVP should include these tools.

### Select / Move

Allows the user to select an existing annotation and move or adjust it.

Expected behavior:
- Click annotation to select.
- Drag to move.
- Handles appear for resize when relevant.
- Delete key removes selected annotation.

### Crop

Allows the user to trim screenshot boundaries.

Expected behavior:
- User activates crop.
- Crop handles appear around the screenshot.
- User adjusts boundaries.
- User confirms crop.
- The image updates.

Crop should be simple and fast.

### Arrow

One of the most important tools.

Expected behavior:
- User selects Arrow.
- Drags from start to end.
- Arrow appears.
- Arrow should look clean by default.
- Default arrow should be visually pleasant and readable.

Arrow should support:
- color
- stroke width
- maybe curved arrow later, but not needed for MVP

### Line

Simple straight line.

Used for underlining, pointing, or connecting.

### Rectangle

Used to highlight UI areas.

Expected default:
- no fill
- colored stroke
- readable stroke width
- optional rounded corners later

### Ellipse

Used to circle areas.

Similar style to rectangle.

### Freehand Pen

Used for quick sketching.

Should feel smooth enough but does not need to be advanced.

### Text

Used to add comments.

Expected behavior:
- Click on screenshot.
- Text input appears.
- User types.
- Text remains editable.
- Default text should be readable.
- Text should support color and size.

The text tool should not feel like a heavy text editor.

### Blur / Pixelate

Very important tool.

Used to hide private information manually.

Expected behavior:
- User selects Blur.
- User drags over an area.
- The selected area becomes blurred or pixelated.
- User can adjust or remove the blur object.

This tool is also the foundation for future AI secret hiding.

Blur should feel safe and obvious. The user should clearly see that sensitive information is hidden.

### Number Marker / Step Marker

Useful for tutorials and bug reports.

Expected behavior:
- User clicks on screenshot.
- Numbered circle appears: 1, 2, 3, etc.
- The app automatically increments numbers.

This can be MVP or shortly after MVP. It is very useful for technical screenshots.

---

## 11. Export Experience

Export should be extremely simple.

Primary export action:
- Copy image to clipboard.

Secondary actions:
- Save PNG.
- Share/export.
- Maybe drag image out of editor later.

After editing, the user should be able to press one shortcut or one button and paste the final image into:
- Slack
- Telegram
- email
- Linear
- Jira
- GitHub
- ChatGPT
- Claude
- Cursor
- documentation

The app should optimize for “capture and paste.”

---

## 12. AI Feature 1: Auto-Hide Secrets

This is one of the main future differentiators.

The feature should help users safely share screenshots without manually searching for secrets.

User problem:

People often take screenshots of:
- terminals
- dashboards
- admin panels
- databases
- logs
- Stripe
- AWS
- GitHub
- Linear/Jira
- CRM systems
- private chats
- browser pages with tokens
- code editors
- API tools

These screenshots often contain sensitive information.

The app should help detect and hide that information automatically.

### User Flow

1. User captures a screenshot.
2. Screenshot opens in editor.
3. User clicks “Auto-hide secrets.”
4. App analyzes the screenshot locally.
5. App finds potentially sensitive areas.
6. App places blur/pixelate overlays over those areas.
7. User reviews the result.
8. User can adjust, remove, or add blur manually.
9. User exports the sanitized screenshot.

Important: the user should stay in control.

The feature should not silently and permanently modify the image without review.

### Sensitive Data Types

The app should aim to detect:

- emails
- phone numbers
- passwords
- password fields
- API keys
- auth tokens
- JWT tokens
- bearer tokens
- session IDs
- cookies
- credit card-like numbers
- private URLs with tokens
- environment variables
- database connection strings
- SSH keys
- private keys
- crypto wallet addresses
- account IDs
- personal names
- addresses
- private messages
- private customer data

For the MVP discussion, AI detection can be conceptual. The important product behavior is:

“AI suggests sensitive regions, but the user confirms the result.”

---

## 13. AI Feature 2: Local Screenshot Description for LLMs

This is the second major differentiator.

User problem:

People increasingly use paid LLMs for work. They often send screenshots to explain bugs, UI problems, design states, errors, or app behavior.

But screenshots can be:
- expensive to process
- token-heavy
- unnecessary if the useful information can be summarized
- risky because they may contain sensitive data
- slow to upload
- annoying to explain manually

The app should help convert a screenshot into compact text context locally.

### Concept

The app generates a local description of what is visible in the screenshot.

The output should be useful for pasting into ChatGPT, Claude, Cursor, Codex, or other paid AI tools.

Instead of sending a raw screenshot, the user can send:

- concise description
- extracted visible text
- detected app/window context
- visible error messages
- structured explanation
- optional sanitized screenshot

### User Flow

1. User captures a screenshot.
2. Screenshot opens in editor.
3. User clicks “Describe screenshot.”
4. App analyzes the screenshot locally.
5. App generates a concise text description.
6. User reviews the text.
7. User copies the description.
8. User pastes it into an LLM chat.

### Example Output

Example for developer screenshot:

“Screenshot shows an Xcode project with a build error. The selected file appears to be CaptureService.swift. The error message indicates that screen capture permission is missing or not granted. The app is likely trying to use macOS screen capture APIs without proper Screen Recording permission. The left sidebar shows the project navigator, and the main editor area shows Swift code related to screenshot capture.”

Example for UI screenshot:

“Screenshot shows a checkout page with a payment form. The user appears to be entering card details. There is a validation error under the postal code field. The main issue is that the form does not allow submission because one required field is invalid.”

Example for terminal screenshot:

“Screenshot shows a terminal command failing during package installation. The visible error suggests a dependency conflict between package versions. The relevant lines mention peer dependency resolution and npm install failure.”

### Value Proposition

The feature helps users:
- use fewer paid LLM tokens
- avoid uploading sensitive screenshots
- explain screenshots faster
- turn visual context into clean text
- debug faster with AI tools
- share better bug reports

The positioning:

“Describe my screenshot locally before I send it to AI.”

or:

“Turn screenshots into AI-ready context.”

---

## 14. Privacy Philosophy

The app should be privacy-first.

This is very important because screenshots often contain sensitive data.

Core privacy principles:

- Screenshots stay local by default.
- AI features should be local-first.
- No automatic cloud upload.
- No automatic sharing.
- User must explicitly choose to export, copy, upload, or send.
- Auto-hide secrets should happen locally when possible.
- Screenshot description should happen locally when possible.
- If cloud AI is ever added, it should be optional and clearly labeled.

The product should feel safe for professional use.

Target users should trust the app with:
- code
- tokens
- company dashboards
- private chats
- business data
- customer data
- financial information

The product should not feel like it is collecting screenshots.

---

## 15. Design Style

The visual style should be macOS-native and utility-focused.

Design keywords:

- native
- compact
- fast
- precise
- calm
- minimal
- sharp
- professional
- lightweight
- slightly technical
- privacy-oriented

The app should avoid:

- heavy gradients
- playful SaaS visuals
- large marketing-style buttons
- complex sidebars
- dashboard-like layouts
- AI chatbot-style UI as the main interface
- too many colors
- full-screen workspace feeling

The app is not a social product, not a design suite, and not an AI chat app.

It is a screenshot tool first.

---

## 16. MVP Scope

The MVP should be a Shottr-like screenshot capture and editor.

MVP must include:

- global hotkey capture
- native-feeling selection capture
- compact editor window
- top toolbar
- crop
- arrow
- line
- rectangle
- ellipse
- freehand pen
- text
- blur/pixelate
- copy to clipboard
- save PNG
- undo/redo
- basic settings

AI can be represented in the product concept, but does not need to be fully implemented in the first technical MVP.

The MVP should prove:

1. Capture feels excellent.
2. Editor feels fast and useful.
3. Manual blur works well.
4. Copy/save flow is convenient.
5. Toolbar design feels close to Shottr-like utility UX.

---

## 17. Out of Scope for MVP

The MVP should not include:

- full image editing
- complex layer panel
- team collaboration
- cloud storage
- account system
- subscription system
- video recording
- advanced asset library
- design templates
- complex background editor
- multi-page documents
- screenshot history, unless very simple
- AI chat interface
- full OCR management interface
- Figma-like canvas behavior

The MVP should stay small.

The product should become great by being fast and focused, not by having many features.

---

## 18. Long-Term Direction

After the MVP is solid, the app can grow in these directions:

### AI Privacy Tools

- Auto-hide secrets.
- Detect sensitive areas.
- Suggest what should be blurred.
- Explain why something was marked sensitive.
- Allow user to accept/reject suggestions.

### LLM Workflow Tools

- Generate local screenshot descriptions.
- Extract visible text.
- Generate bug report prompt from screenshot.
- Generate “explain this UI issue” prompt.
- Generate “ask a coding assistant” prompt.
- Copy image + context together.

### Developer-Focused Features

- Better terminal/code screenshot understanding.
- Detect error messages.
- Extract stack traces.
- Recognize app names and windows.
- Generate structured debugging context.

### Screenshot Enhancement

- Beautiful background.
- Rounded corners.
- Shadow.
- Padding.
- Device/window frames.
- Step markers.
- OCR text copy.
- Scrolling screenshots.

But these should come only after the core capture/editor loop feels excellent.

---

## 19. Main Product Differentiation

The app starts as a Shottr-like screenshot editor.

The long-term differentiation is:

1. Privacy-first screenshot sanitization.
2. Local AI screenshot understanding.
3. Better workflows for people who send screenshots to paid LLMs.

The product should not compete only on annotation tools.

It should eventually own the workflow:

“Prepare this screenshot for safe sharing or AI use.”

This includes:
- capture
- annotate
- hide secrets
- describe
- copy
- send

The unique product category could be:

“AI-ready screenshot editor.”

---

## 20. Product Personality

The app should feel like a tool made by someone who deeply understands daily screenshot workflows.

It should feel:
- fast enough for developers
- clean enough for designers
- safe enough for business users
- simple enough for non-technical users
- powerful enough for AI-heavy workflows

The user should feel:

“This saves me time every day.”

Not:

“This is another complicated editor.”

---

## 21. One-Sentence Description

A fast native macOS screenshot editor inspired by Shottr, with a compact toolbar-based annotation workflow and local AI features for hiding secrets and turning screenshots into concise LLM-ready descriptions.

---

## 22. Short Product Description

The app is a macOS screenshot utility for people who work with screenshots and AI tools every day. It provides a native-feeling capture flow, a compact Shottr-like editor with annotation and blur tools, and future local AI features that automatically hide sensitive information and describe screenshots as concise text context for paid LLMs.

---

## 23. Agent Discussion Goal

The next step is to discuss this product description and convert it into architectural decisions.

The discussion should focus on:

- What exact MVP scope should be chosen.
- How closely the editor should follow Shottr’s UX pattern.
- Which features are essential for the first useful version.
- How to keep the app fast and minimal.
- How to design the toolbar.
- How to prepare the architecture for AI features without building them too early.
- How to preserve local-first privacy.
- How to avoid turning the product into a heavy editor.
