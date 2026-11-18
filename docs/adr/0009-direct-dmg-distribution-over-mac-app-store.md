---
status: superseded by ADR-0021
---

# Direct DMG distribution as the primary channel, not the Mac App Store

Znymok ships as a notarized DMG (built by `scripts/build-dmg.sh`, released via the `v*`-tag
workflow) with **Sparkle 2** for in-app one-click update-and-relaunch. The beta to friends is
gated by unique one-time download links served from `apps/web` on Vercel, which doubles as
per-tester download tracking. The Mac App Store is *not* the primary channel and the app is
**not sandboxed**.

Why: MAS requires the App Sandbox, and two roadmap items conflict with it. (1) The global
hotkey is a CGEventTap requiring the Accessibility permission (ADR 0005) — sandboxed apps
cannot create keystroke-consuming taps. The only sandbox-legal alternative is Carbon
`RegisterEventHotKey`, which ADR 0005 already rejected as legacy API and an unwanted
dependency; it is not an escape hatch we plan to use. (2) Is not fixable at all:
**scrolling capture** (roadmap Layer 9) must post synthetic scroll events to other apps,
which the sandbox forbids, and Accessibility will be required for it regardless. MAS would also ban Sparkle, add review
latency to every layer release, and take a commission. CleanShot X — the breadth benchmark —
distributes direct for the same structural reasons.

Considered and rejected: **TestFlight for the friends beta** (built-in whitelist, updates,
crash reporting — but drags in the sandbox and App Store signing today); **MAS-primary**
(discoverability, but cuts scrolling capture and Sparkle); **dual-track MAS compatibility**
(keeping every feature sandbox-clean costs discipline on each layer for a channel we may
never use). A sandboxed MAS build with a reduced feature set remains possible later as an
*additional* channel; nothing in this decision precludes it except the features named above.
