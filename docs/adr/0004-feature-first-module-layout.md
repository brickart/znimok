# Organize the macOS app feature-first, each feature split into pure Core, thin Live, and UI

ADR 0001 commits us to rebuilding in vertical feature layers, and the macOS source is organized
the same way: **feature-first**. Each feature is one top-level folder that owns its whole
vertical — a pure-Swift `Core/` (value types, state machines, decision logic; no AppKit/SwiftUI/
ScreenCaptureKit/TCC, so it is unit-testable without launching the app), a thin `Live/` shell
(the real `SCScreenshotManager`, TCC checks, NSEvent hotkey — verified by hand-running), and a
`UI/` (SwiftUI/AppKit views). `App/` is a pure composition root: `@main`, the `MenuBarExtra`
scene, `AppDelegate` (activation-policy flips), and an `AppCoordinator` that wires `Live*`
implementations into the features' `Core` protocols. `Shared/` holds cross-cutting code used by
two or more features (`Models/`, `Extensions/`, `DesignSystem/`). Features talk to each other
only through `Core` protocols, never by importing another feature's `Live/`, so a feature can be
added or removed as a single folder.

This keeps ADR 0001's pure/shell purity split — the rebuild's main defense against "tangled code
that silently doesn't work" — applied *per feature* rather than globally. It also matches where
this app is heading: the future features (scrolling capture, video recording, GIF export, video
editor, front-camera recording) are all vertical additions to the Capture and Edit/Export
domains, so each lands as a new folder with zero restructuring. Folders are created lazily as
each layer arrives; the convention (`Core/Live/UI`) is the fixed contract.

Considered and rejected: a **layer-first** layout (`App/Core/Features/Models` split by technical
role) — clean on paper, but a single big feature like the video editor smears across all four
trees, so understanding or deleting one feature means hunting in four places. Also rejected: a
**single global Core** holding the raw system calls — ScreenCaptureKit and TCC are inherently
impure (async, IO, system state), so that "Core" would not be testable, defeating ADR 0001.
