# Znymok Roadmap

Re-sequenced **2026-11-19** for the Mac App Store launch ("Re-sequenced roadmap to the MAS launch,
plus replacement ADRs", #113). It replaces the 2026-10-02 layer list. The rebuild process from
ADR 0001 is unchanged: each **Layer** is a vertical stage with a pure core, run by hand before the
next begins. Layers now have **names, not numbers**. Layers 1–5 keep their numbers as history.

**Dates live in the GitHub Project [1.0 Launch](https://github.com/users/brickart/projects/7)**
(Roadmap view), not in this file. This file holds the order, the reasons, the cut order and the
fixed checkpoints.

> **Out of date since 2026-12-12.** 1.0 now ships direct and free, not on the Mac App Store
> ("Distribution model revisited", #128; "Re-estimate the route to submission", #127). The Project
> above is current. This file is rewritten during Launch Polish (#138).

**Status:** Layers 1–5 and the Hand-Drawn identity (rough strokes, Playpen Sans, Freehand, Clean
Style) are merged. No DMG was ever cut: the Friends Release (#63) is now the first sandboxed
TestFlight build, at the end of the Sandbox stage ("Friends Release testers' move to TestFlight and
the MAS build", #117).

## The north star, in one line

> Screenshots that explain themselves. Sketch it, hide the secrets, paste. Nothing leaves your Mac.

The bold, simple annotation app the incumbents are leaving, deep in Share Preparation rather than
broad across capture types. See `vision.md`.

## Fixed checkpoints

- **Now · Apple Developer Program.** Enroll as an individual (the owner's FOP), then sign the
  paid-apps agreement, add tax and banking, join the Small Business Program, and create the App
  Store Connect record (it reserves the name). TestFlight can't start without it.
- **Friends Release:** the first TestFlight build, at the end of the Sandbox stage, to friends
  invited by email. Every build is sandboxed from the start.
- **5–12 January · price vote** among TestFlight Beta testers ($19.99 / $24.99 / $29.99).
- **15 January · price lock and scope freeze.** Anything on the cut list that isn't on TestFlight
  by then moves to the first update. After the freeze, only Launch Polish and bug fixes.
- **Late January 2027 · submission.** The date is fixed and the scope flexes.

The calendar is planned at about 4 hours per working day, with 24 December – 1 January off. That
gives roughly 136 hours against roughly 150 estimated, so the cut order below is expected to be used.

## Sequence

### Sandbox
Goes first because TestFlight needs a sandboxed build, and building every later layer inside the
sandbox avoids a "works unsandboxed" surprise at submission.

- App Sandbox entitlements. One sandboxed target, no channel flags (ADR 0021).
- Screenshot Shortcuts move to Carbon `RegisterEventHotKey` (ADR 0023). The CGEventTap and the
  Accessibility permission go; **Screen Recording is the only permission**.
- Sparkle, `appcast.xml` and the DMG, notarize and EdDSA steps of the release workflow are removed.
  No DMG ever shipped, so there is no one to migrate.
- The release workflow uploads to App Store Connect instead.

### 🚩 Milestone · Friends Release (first TestFlight build) — #63, #70
Already built and kept: Sentry crash reporting with opt-out, prefilled GitHub bug report. Needs the
placeholder icon (#81) and the Sandbox stage. Friends are added by **TestFlight email invite**; that
invite list is the Friends Release cohort, and each of them gets a **lifetime Pro offer code** at
Public Launch. Later, a capped **public TestFlight link** opens the wider TestFlight Beta before the
price vote; those testers get the vote, not a code.

### Capture Modes (#82)
Window capture (hover-highlight pick), the user-facing full-screen hotkey, and the instant-copy path
that skips the editor. Defaults **⌘⇧1** area, **⌘⇧2** full screen during development; the move to
⌘⇧3/4 comes with Onboarding in Launch Polish. Builds on "Capture session as one state machine"
(#96), which lands first.

Repeat capture is dropped ("First-run onboarding for the MAS build", #119). If it returns, it's an
action in the Capture Toolbar after launch.

Out: timed capture, multi-display overlay, scrolling capture (`feature-ideas.md`).

### Export (#83)
Drag-and-drop out of the editor. **⌘S** saves silently to a folder (a security-scoped bookmark in the
sandbox); **⌘⇧S** opens the native panel for a one-off location. No filename templates, no JPEG, no
1x/2x toggle (ADR 0007, ADR 0017).

### OCR
Local text recognition via the Vision framework. **Pro** (ADR 0022). Two entry points: a dedicated
capture mode (hotkey → region → recognized text to the clipboard, no editor) and a "Copy Text"
action in the Temporary Editor. The text recognition core is shared with Secret Detection, so OCR
comes first.

### Secret Detection
On-device **Secret Detection** with its built-in rules, **free**: it proposes Manual Redactions the
user keeps or removes. Then **Custom Secret Rules** (**Pro**) on top. Reuses OCR's text recognition.

### Pro Unlock
StoreKit 2: one non-consumable plus restore, gating OCR, Clean Style and Custom Secret Rules. Built
after the features, because TestFlight Beta builds (0.x) unlock everything anyway. Tested with Xcode's
StoreKit Testing and sandbox purchases on TestFlight.

### Launch Polish
- **Onboarding**, decided in "First-run onboarding for the MAS build" (#119): a window at first
  launch with Welcome → Screen Recording → Shortcut Choice (with the Key Test) → Ready. The default
  shortcuts move to **⌘⇧3** full screen and **⌘⇧4** area here, with the Shortcut Choice step; ⌘⇧5
  stays with macOS (ADR 0018, amended). The look comes from "Prototype · Onboarding window".
- **Review Notes** draft: exact steps to capture, why the system picker doesn't fit, no audio,
  nothing leaves the Mac, Screen Recording is the only permission, and the ⌘⇧3/4 takeover is the
  user's own choice.
- **Final app icon**, designed in parallel from December and finished by mid-January; this stage
  only drops it in.
- App Store listing, then **submit**.

### 🚩 Milestone · Public Launch (1.0.0)
The first Mac App Store release, with Pro sold in-app. About 30% off in launch week. Friends Release
testers get their lifetime Pro offer codes.

## Cut order

If time runs short, drop from the top:

1. **Custom Secret Rules** (decided at the 15 January freeze)
2. **⌘⇧3/4 takeover**: Onboarding ships without the Shortcut Choice step, and ⌘⇧1/2 stay as defaults
3. **Instant copy**

Never dropped: Sandbox, Secret Detection with its built-in rules, OCR (Pro needs content), Pro Unlock,
the final icon.

**Backdrop** is already out of 1.0. It was a stretch goal ("in 1.0 if it fits by early January",
ADR 0022), and with the holidays off it can't fit. It's the first post-launch update.

## After launch

Nothing after 1.0 is committed.

- 1.0.x fixes from the first reviews and crash reports.
- **Backdrop**, the first Pro update.
- **Capture Toolbar** on ⌘⇧5, like the native Screenshot toolbar: pick a capture mode from one bar.
  Until it ships, ⌘⇧5 stays with macOS (#119).
- Whatever the cut order dropped.
- A new wayfinder map decides year one (Collage, growth). Candidates live in `feature-ideas.md`.

## Pricing

Decided in "Pro bundle and pricing on the Mac App Store" (#112); see ADR 0022.

- **Free** is complete for capturing, annotating, redacting and exporting: every capture mode, every
  annotation tool in the Hand-Drawn Style, Manual Redaction, Secret Detection with its built-in
  rules, and every export path.
- **Pro** is one one-time in-app purchase: OCR, Clean Style, Custom Secret Rules, and Backdrop once
  it ships. A feature never moves from free into Pro.
- **Price:** **$19.99 working default**, since Backdrop misses 1.0. TestFlight testers vote between
  $19.99, $24.99 and $29.99 from 5 to 12 January, and the owner makes the final call by 15 January.
  About 30% off in launch week. Family Sharing off. Apple's automatic prices in every country, no PPP.
- **Timing:** the Pro purchase is live from the Public Launch (1.0.0). TestFlight Beta builds (0.x)
  unlock everything.
- **The site** keeps its "free forever, OCR free" copy until the site rebuild; testers hear about
  the change directly.

## Distribution

The **Mac App Store is the only channel**, with one sandboxed build (ADR 0021, which supersedes ADRs
0009 and 0011). Pro is sold only in-app. Every pre-launch build, the Friends Release included, goes
through TestFlight. The DMG, Sparkle and appcast pipeline never shipped and is removed in the Sandbox
stage.

## Parked

Ideas not on the route live in `docs/feature-ideas.md`.
