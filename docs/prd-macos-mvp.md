# PRD: Znimok macOS MVP

## Problem Statement

Technical Specialists share screenshots constantly through chats, Jira tickets, documentation, support threads, and AI tools. Their current workflow is fragmented: capture with a system tool, annotate with another tool, manually hide sensitive information, then copy or save the final result.

Znimok needs an MVP that feels like a small native macOS utility, not a heavy editor. The first product version must make Share Preparation fast: capture a region, explain the important area, hide sensitive content, and copy or save the prepared result.

## Solution

Build the Znimok macOS MVP as a menu bar screenshot utility with a single Capture-to-Editor Flow.

The user presses the global screenshot shortcut or chooses Take Screenshot from the menu bar. Znimok starts Region Capture on the active display, opens the captured region in a centered Temporary Editor, and gives the user a compact single-row Editor Header with the MVP Toolset. The editor supports Editable Annotations, Manual Redaction, Edit History, Keyboard-First Editing, contextual style controls, basic zoom, Copy Image, and Save PNG.

AI features, web marketing work, screenshot history, and advanced capture modes are explicitly out of scope for this PRD.

## User Stories

1. As a Technical Specialist, I want to press a global shortcut to start capture, so that I can begin a screenshot without opening a normal app window.
2. As a Technical Specialist, I want Znimok to live in the menu bar, so that it feels like a lightweight system utility.
3. As a Technical Specialist, I want a menu bar item for Take Screenshot, so that I can start capture without remembering the shortcut.
4. As a Technical Specialist, I want a minimal menu bar menu, so that the app does not feel settings-heavy.
5. As a Technical Specialist, I want the development default shortcut to be Cmd+Shift+1, so that the MVP can be tested quickly.
6. As a Technical Specialist, I want the screenshot shortcut to be configurable, so that I can avoid conflicts with my Mac setup.
7. As a Technical Specialist, I want Znimok to ask for missing macOS permissions clearly, so that I understand what is required before capture works.
8. As a Technical Specialist, I want a focused Permission Setup window, so that setup does not feel like marketing onboarding.
9. As a Technical Specialist, I want permission rows with status checks, so that I can see which permissions are missing or granted.
10. As a Technical Specialist, I want the Permission Setup window to use a visual placeholder, so that the layout is ready for a future product or marketing image.
11. As a Technical Specialist, I want Znimok to show Permission Setup only when required permissions are missing, so that granted users are not interrupted.
12. As a Technical Specialist, I want Znimok to show Permission Setup again when I try to capture without permission, so that failed capture requests are understandable.
13. As a Technical Specialist, I want closing Permission Setup to keep Znimok in the menu bar, so that I can grant permissions later.
14. As a Technical Specialist, I want Permission Setup to show a completed state when all permissions are granted, so that I know Znimok is ready.
15. As a Technical Specialist, I want the completed permission state to close automatically after a short delay, so that setup finishes without extra friction.
16. As a Technical Specialist, I want Region Capture to start on the display containing my mouse cursor, so that capture follows my current focus.
17. As a Technical Specialist, I want to drag a rectangular region, so that I can capture only the useful part of my screen.
18. As a Technical Specialist, I want the capture overlay to feel precise and low-noise, so that the first interaction feels native.
19. As a Technical Specialist, I want Escape to cancel capture, so that I can back out safely.
20. As a Technical Specialist, I want selections smaller than 6 x 6 px to cancel silently, so that accidental tiny drags do not open junk screenshots.
21. As a Technical Specialist, I want any existing editor to remain open if a new capture is cancelled, so that I do not lose the previous screenshot.
22. As a Technical Specialist, I want a successful new capture to replace the existing editor, so that I never accumulate many screenshot windows.
23. As a Technical Specialist, I want the editor to open after every successful capture, so that Share Preparation is always the next step.
24. As a Technical Specialist, I want the editor to open centered on the active display, so that it feels intentional and easy to find.
25. As a Technical Specialist, I want tiny captures to open in a useful minimum-size editor, so that the tools remain usable.
26. As a Technical Specialist, I want large captures to fit within the display, so that the editor does not open larger than my screen.
27. As a Technical Specialist, I want to resize the editor within constraints, so that I can adapt the workspace to the screenshot.
28. As a Technical Specialist, I want one Temporary Editor window, so that the app stays focused on the current screenshot.
29. As a Technical Specialist, I want no screenshot library or project workspace, so that Znimok stays fast and temporary.
30. As a Technical Specialist, I want the editor to close without an unsaved-changes prompt, so that it behaves like a utility rather than a document editor.
31. As a Technical Specialist, I want Escape in the editor to cancel the most local state first, so that it does not close the window while I am editing.
32. As a Technical Specialist, I want Escape to close the editor when nothing is selected or active, so that I can dismiss it quickly.
33. As a Technical Specialist, I want a single-row Editor Header, so that tools and actions are compact and visible.
34. As a Technical Specialist, I want traffic lights, app name, tools, modifiers, and export actions in the header, so that the editor resembles a native utility.
35. As a Technical Specialist, I want no sidebars or persistent properties panels, so that the screenshot remains the focus.
36. As a Technical Specialist, I want a subtle checkerboard canvas, so that screenshot bounds are visible without visual noise.
37. As a Technical Specialist, I want basic zoom controls and a visible zoom percentage, so that I can inspect and edit large screenshots.
38. As a Technical Specialist, I want Select/Move, Arrow, Rectangle, Text, and Blur tools, so that the MVP covers the essential annotation workflow.
39. As a Technical Specialist, I want no Crop tool in the MVP editor, so that region selection remains the crop step.
40. As a Technical Specialist, I want the active tool to stay selected after creating an annotation, so that I can add repeated arrows, labels, rectangles, or redactions quickly.
41. As a Technical Specialist, I want to press V for Select/Move, so that I can return to editing objects quickly.
42. As a Technical Specialist, I want to press A for Arrow, so that I can point at important details quickly.
43. As a Technical Specialist, I want to press R for Rectangle, so that I can highlight UI regions quickly.
44. As a Technical Specialist, I want to press T for Text, so that I can add explanations quickly.
45. As a Technical Specialist, I want to press B for Blur, so that I can redact sensitive information quickly.
46. As a Technical Specialist, I want Cmd+Z and Cmd+Shift+Z for undo and redo, so that I can recover from mistakes.
47. As a Technical Specialist, I want visible Undo and Redo buttons, so that edit history is discoverable.
48. As a Technical Specialist, I want Delete or Backspace to remove the selected annotation, so that cleanup is fast.
49. As a Technical Specialist, I want Cmd+C to copy the prepared screenshot result, so that I can paste it into chat, Jira, docs, or AI tools.
50. As a Technical Specialist, I want Cmd+S to save a PNG, so that I can keep a file when needed.
51. As a Technical Specialist, I want Editable Annotations, so that I can adjust arrows, rectangles, text, and redactions after creating them.
52. As a Technical Specialist, I want selected annotations to move by dragging, so that I can refine placement.
53. As a Technical Specialist, I want rectangle and redaction annotations to resize, so that I can fit them precisely.
54. As a Technical Specialist, I want arrow endpoints to be adjustable, so that I can point exactly where intended.
55. As a Technical Specialist, I want text to remain editable, so that I can correct labels without deleting them.
56. As a Technical Specialist, I want style controls to apply to selected objects, so that I can adjust existing annotations.
57. As a Technical Specialist, I want style choices to become session defaults, so that repeated annotations stay consistent.
58. As a Technical Specialist, I want Shift to constrain arrows to horizontal, vertical, or 45-degree angles, so that neat arrows are easy.
59. As a Technical Specialist, I want Shift to constrain rectangles to squares, so that simple shapes are easy.
60. As a Technical Specialist, I want no smart guides or snapping in MVP, so that editing remains simple.
61. As a Technical Specialist, I want orange-red as the default annotation color, so that callouts are high-visibility.
62. As a Technical Specialist, I want stroke widths as discrete choices, so that styling stays simple.
63. As a Technical Specialist, I want text sizes as simple choices, so that the Text tool does not become a typography editor.
64. As a Technical Specialist, I want color controls as preset swatches, so that the header stays compact.
65. As a Technical Specialist, I want no RGB, hex, or full system color picker in MVP, so that color choice does not become a design-tool feature.
66. As a Technical Specialist, I want Rectangle Fill support, so that we can validate compact stroke and background color controls.
67. As a Technical Specialist, I want rectangle fill to remain lightweight, so that the MVP does not grow an opacity/style panel.
68. As a Technical Specialist, I want Manual Redaction to be available in MVP, so that I can hide sensitive information before sharing.
69. As a Technical Specialist, I want the toolbar label to be familiar as Blur, so that I understand the tool immediately.
70. As a Technical Specialist, I want Pixelate to be the default redaction mode, so that hidden information feels safely hidden.
71. As a Technical Specialist, I want Blur as an optional redaction mode, so that I can choose softer hiding when appropriate.
72. As a Technical Specialist, I want redaction strength as Light, Medium, and Strong, so that redaction remains simple and testable.
73. As a Technical Specialist, I want Strong pixelation as the default, so that weak redaction is not accidentally shared.
74. As a Technical Specialist, I want redactions to remain editable before export, so that I can reposition or resize them.
75. As a Technical Specialist, I want copied and saved images to flatten redactions, so that hidden content is not recoverable from the output.
76. As a Technical Specialist, I want Copy Image to always copy the full edited screenshot result, so that selection state never changes what gets pasted.
77. As a Technical Specialist, I want exported output to exclude the checkerboard and editor chrome, so that the result contains only the screenshot bounds.
78. As a Technical Specialist, I want Copy Image to leave the editor open with subtle confirmation, so that I can keep working after copying.
79. As a Technical Specialist, I want Save PNG to open the native Save panel, so that saving feels predictable on macOS.
80. As a Technical Specialist, I want timestamped default PNG filenames, so that saved screenshots are named sensibly.
81. As a Technical Specialist, I want Save PNG to leave the editor open with subtle confirmation, so that I can continue editing or copying.
82. As a Technical Specialist, I want no automatic Finder reveal after save, so that the flow stays quiet.
83. As a Technical Specialist, I want no original-copy export mode in MVP, so that Copy always means the prepared result.
84. As a Technical Specialist, I want no image import or paste-image entry path in MVP, so that Znimok stays focused on capture.
85. As a Technical Specialist, I want no AI tools in MVP, so that the first version focuses on capture and editing quality.
86. As a Technical Specialist, I want no web app or marketing page work in this PRD, so that the macOS utility ships first.
87. As a developer, I want Internal Devtools in debug builds, so that I can force and inspect important window states.
88. As a developer, I want a debug-only bottom-right Devtools button, so that debug controls are discoverable during development.
89. As a developer, I want Permission Setup devtools to toggle permission row states, so that I can test animations and completion behavior.
90. As a developer, I want Editor devtools to inspect annotation data, selected object state, history stack depth, and export metadata, so that editor behavior can be debugged quickly.
91. As a developer, I want Internal Devtools absent from release builds, so that end users never see debug UI.

## Implementation Decisions

- Build the MVP around the existing native macOS app target rather than the web app.
- Keep Znimok as a Menu Bar Utility with no persistent main app window.
- Add an app shell module responsible for menu bar lifecycle, menu actions, preferences, global shortcut registration, and editor window activation behavior.
- Add a minimal MVP Menu with Take Screenshot, Preferences, and Quit Znimok.
- Add MVP Preferences with only a global shortcut recorder, launch-at-login if easy, and app version/about details.
- Use Cmd+Shift+1 as the MVP development default Screenshot Shortcut, with configurability in Preferences.
- Add a Permission Setup module that models required permission rows, missing/granted/checking/completed states, completion timing, and retry behavior.
- Permission Setup should appear only when permissions are missing or capture is requested without required permission.
- Permission Setup should use a placeholder visual area for a future product or marketing image.
- Permission Completion should show completed checks, a ready title, an immediate Done action, and auto-close after about 1.2-1.5 seconds.
- Add Region Capture for a single active display only, determined by the mouse cursor location when capture starts.
- Region Capture accepts rectangular selections of at least 6 x 6 px.
- Selections smaller than 6 x 6 px cancel silently and preserve any existing editor.
- Window, full-screen, timed, scrolling, previous-area, and true multi-screen capture modes are post-MVP.
- New capture requests while an editor is open should start capture first and replace the editor only after a successful new capture.
- Add a Temporary Editor window that opens after successful capture and is centered on the active display.
- Enforce a useful minimum editor size around 720 x 480 pt and a maximum relative to the active display.
- Allow constrained manual editor resizing.
- Small captures should be centered on the canvas; large captures should initially fit in the available window.
- Closing the Temporary Editor discards the screenshot session immediately without an unsaved-changes prompt.
- Add a single-row Editor Header containing traffic lights, app name, MVP tools, contextual modifiers, Undo/Redo, zoom, Copy Image, and Save PNG.
- Keep all tools and actions in the Editor Header; do not add sidebars, persistent inspectors, or multi-row toolbars.
- Use a subtle checkerboard Canvas Background around the screenshot.
- Add Basic Zoom with visible zoom percentage and controls for zoom in, zoom out, and fit/reset.
- Implement the MVP Toolset: Select/Move, Arrow, Rectangle, Text, Manual Redaction, Undo/Redo, delete selected, Copy Image, and Save PNG.
- Do not include an editor Crop tool in MVP because Region Capture is the crop step.
- Implement Keyboard-First Editing with V, A, R, T, B, Esc, Delete/Backspace, Cmd+Z, Cmd+Shift+Z, Cmd+C, and Cmd+S.
- Tool Persistence is required: after creating an annotation, the active tool remains selected.
- Add an Annotation Model as a deep module that represents Editable Annotations independently from SwiftUI view rendering.
- Annotation objects should support selection, movement, deletion, minimal adjustment, and style changes.
- Text annotations remain editable.
- Rectangle and Manual Redaction annotations are resizable.
- Arrow endpoints are adjustable.
- Add Shift Constraints for arrows and rectangles.
- Add an Edit History module as a deep module for undo/redo behavior.
- Edit History should support visible buttons and keyboard shortcuts.
- Use high-visibility orange-red as the default annotation color.
- Use compact preset Color Swatches rather than RGB, hex, or system color picker controls.
- Stroke width should use discrete options from ultra-thin to wide.
- Text size should use simple choices such as small, medium, and large.
- Session Style Defaults should remember style changes during the current app session, without persistent style preferences.
- Rectangle Fill is included in MVP, but only as lightweight fill support with a none option.
- Manual Redaction may be labeled Blur in the toolbar, but Pixelate is the default effect.
- Manual Redaction supports Pixelate and Blur modes, with discrete light/medium/strong strength choices.
- Strong is the default strength for pixelation.
- Redactions remain editable objects in the editor and are flattened during copy/save export.
- Add a Rendering/Export module that produces the final screenshot-bounds-only image.
- Copy Image always copies the full edited screenshot result, regardless of selected object state.
- Save PNG opens the native macOS Save panel with a timestamped default filename.
- Copy Image and Save PNG leave the editor open with subtle success feedback.
- Exported output must not include checkerboard, padding, window chrome, or editor UI.
- Add Internal Devtools as debug-build-only UI opened from a small bottom-right button and shown in a dialog.
- Permission devtools should force permission row states.
- Editor devtools should inspect annotation data, selected object state, history stack depth, and export metadata.
- Internal Devtools must be absent from release builds.

## Testing Decisions

- Tests should focus on external behavior and stable module contracts, not SwiftUI implementation details or private view structure.
- Annotation Model tests should cover creating, selecting, moving, resizing, deleting, editing text, adjusting arrow endpoints, changing styles, Tool Persistence, Session Style Defaults, and Shift Constraints.
- Edit History tests should cover undo/redo stack behavior for annotation creation, movement, resizing, deletion, style changes, text edits, and redaction changes.
- Rendering/Export tests should verify that exports include only screenshot bounds, flatten annotations and redactions, exclude checkerboard/editor chrome, and preserve expected output dimensions.
- Manual Redaction tests should verify pixelate/blur mode selection, strength choices, default strong pixelation, editability before export, and flattening during export.
- Region Capture state tests should cover active-display choice, minimum 6 x 6 px selection, silent tiny-selection cancel, Escape cancel, successful capture, and editor replacement rules.
- Permission Setup tests should cover missing/granted/checking/completed row states, close-without-grant behavior, recapture prompting, completed state, and auto-close timing behavior where practical.
- Preferences tests should cover shortcut configuration behavior without testing native system internals.
- Internal Devtools tests should verify debug-build availability assumptions at the module/state level and release-build exclusion where the build system makes this practical.
- UI and visual polish should be covered by manual QA or snapshot-style checks where appropriate, especially Permission Setup, Editor Header, canvas sizing, and copy/save feedback.
- Current codebase prior art is minimal: the macOS app currently has placeholder SwiftUI views and a placeholder screenshot service, so this PRD expects new testable modules to be introduced rather than extending an existing mature test suite.

## Out of Scope

- AI execution, Auto-hide secrets, local screenshot description, or Copy AI description.
- Web app, marketing page, companion web presence, or landing page work.
- Screenshot history, library, projects, tabs, or persistent workspaces.
- Multiple editor windows.
- Window capture, full-screen capture, timed capture, scrolling capture, previous-area capture, and true multi-screen capture.
- Instant-copy capture flow.
- Editor Crop tool.
- Line, ellipse, freehand pen, number markers, eraser, and share menu tools.
- Paste/import image entry paths.
- Copy original screenshot export mode.
- Drag-out export, macOS share sheet, export formats other than PNG, auto-save folders, and export preferences.
- Persistent default style preferences.
- Full color picker, RGB input, hex input, numeric stroke input, numeric text size input, opacity panel, and advanced fill controls.
- Smart alignment guides, snapping system, minimap, complex zoom panel, and advanced viewport tools.
- Settings-heavy preferences or advanced capture options.
- Public debug UI or release-build Internal Devtools.

## Further Notes

- The PRD uses the glossary in `GLOSSARY.md` as canonical product language.
- The MVP should feel closer to Shottr and native macOS Screenshot than to a design editor or dashboard.
- The capture phase is a major quality gate even though Region Capture is intentionally narrow.
- Internal Devtools are part of MVP acceptance because they support development and verification of stateful UI.
- Dock presence should appear only while the editor is open if macOS behavior supports that cleanly; this should not compromise the Menu Bar Utility model.
