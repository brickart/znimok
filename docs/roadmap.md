# Znymok Roadmap

Re-sequenced **2026-11-19** for the Mac App Store launch ("Re-sequenced roadmap to the MAS launch,
plus replacement ADRs", #113). It replaces the 2026-10-02 layer list. The rebuild process from
ADR 0001 is unchanged: each **Layer** is a vertical stage with a pure core, run by hand before the
next begins. Layers now have **names, not numbers**. Layers 1–5 keep their numbers as history.

**Dates live in the GitHub Project "MAS Launch"** (Roadmap view), not in this file. This file holds
the order, the reasons, the cut order and the fixed checkpoints.

**Status:** Layers 1–5 and the Hand-Drawn identity (rough strokes, Playpen Sans, Freehand, Clean
Style) are merged. The Friends Release (#63) is waiting on the placeholder icon (#81) and the DMG
cut (#70).

## The north star, in one line

> Screenshots that explain themselves. Sketch it, hide the secrets, paste. Nothing leaves your Mac.

The bold, simple annotation app the incumbents are leaving, deep in Share Preparation rather than
broad across capture types. See `vision.md`.

## Fixed checkpoints

- **Friends Release:** cut by the end of November with the placeholder icon. After it, the DMG is
  frozen and every build is sandboxed.
- **5–12 January · price vote** among TestFlight Beta testers ($19.99 / $24.99 / $29.99).
- **15 January · price lock and scope freeze.** Anything on the cut list that isn't on TestFlight
  by then moves to the first update. After the freeze, only Launch Polish and bug fixes.
- **Late January 2027 · submission.** The date is fixed and the scope flexes.

The calendar is planned at about 4 hours per working day, with 24 December – 1 January off. That
gives roughly 136 hours against roughly 150 estimated, so the cut order below is expected to be used.

## Sequence

### 🚩 Milestone · Friends Release (v0.x beta) — #63, #70
Already built: Sparkle auto-update, Sentry crash reporting with opt-out, prefilled GitHub bug report,
signed and notarized DMG, tag-triggered release workflow. Remaining: the placeholder icon (#81), then
cut the DMG and dogfood. Ships unsandboxed, as it is. It's the last DMG; how its testers move to
TestFlight is decided in "Friends Release testers' move to TestFlight and the MAS build" (#117).

### Sandbox
Goes first because TestFlight needs a sandboxed build, and building every later layer inside the
sandbox avoids a "works unsandboxed" surprise at submission.

- App Sandbox entitlements. One sandboxed target, no channel flags (ADR 0021).
- Screenshot Shortcuts move to Carbon `RegisterEventHotKey` (ADR 0023). The CGEventTap and the
  Accessibility permission go; **Screen Recording is the only permission**.
- Sparkle is removed from the code. The appcast server stays up only as long as #117 decides.
- First TestFlight Beta build.

### Capture Modes (#82)
Window capture (hover-highlight pick), the user-facing full-screen hotkey, repeat-previous-area, and
the instant-copy path that skips the editor. Defaults **⌘⇧1** area, **⌘⇧2** full screen, **⌘⇧R**
repeat. Builds on "Capture session as one state machine" (#96), which lands first.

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
- **Onboarding** for the sandboxed build: the Screen Recording ask, and the ⌘⇧3/4/5 takeover if it
  makes 1.0. Designed in "First-run onboarding for the MAS build" (#119). ADR 0018 still holds: the
  system bindings must be turned off by the user.
- **Final app icon**, designed in parallel from December and finished by mid-January; this stage
  only drops it in.
- App Store listing, then **submit**.

### 🚩 Milestone · Public Launch (1.0.0)
The first Mac App Store release, with Pro sold in-app. About 30% off in launch week.

## Cut order

If time runs short, drop from the top:

1. **Custom Secret Rules** (decided at the 15 January freeze)
2. **⌘⇧3/4/5 takeover** (⌘⇧1/2/R stay as defaults)
3. **Repeat capture and instant copy**

Never dropped: Sandbox, Secret Detection with its built-in rules, OCR (Pro needs content), Pro Unlock,
the final icon.

**Backdrop** is already out of 1.0. It was a stretch goal ("in 1.0 if it fits by early January",
ADR 0022), and with the holidays off it can't fit. It's the first post-launch update.

## After launch

Nothing after 1.0 is committed.

- 1.0.x fixes from the first reviews and crash reports.
- **Backdrop**, the first Pro update.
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
0009 and 0011). Pro is sold only in-app. Every pre-launch build after the Friends Release goes
through TestFlight. The DMG, Sparkle and appcast pipeline is frozen after the Friends Release and
removed from the code in the Sandbox stage.

## Parked

Ideas not on the route live in `docs/feature-ideas.md`.
