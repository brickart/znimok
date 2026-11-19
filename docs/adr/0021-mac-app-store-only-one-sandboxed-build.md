# The Mac App Store is the only channel; one sandboxed build

Supersedes ADR 0009 and ADR 0011.

From **Public Launch**, Znymok is sold and updated only through the **Mac App Store**. There is one
sandboxed codebase with no channel-specific feature flags, Pro is sold only as an in-app purchase
(no licence keys), and every pre-launch build goes out through **TestFlight**, the **Friends
Release** included. The DMG, Sparkle and appcast pipeline is removed from the codebase.

**Amended 2026-11-19** ("Friends Release testers' move to TestFlight and the MAS build", #117):
this ADR first kept the DMG for one last Friends Release and the appcast until those testers moved
over. No DMG had shipped yet, so the Friends Release became the first sandboxed TestFlight build and
the pipeline retired before it ever reached a user. There is no tester migration.

Why: the reasons ADR 0009 gave for going direct are gone. The hotkey moves to Carbon
`RegisterEventHotKey`, which needs no permission. Scrolling capture, the one feature App Review
would block, is cut from the north star. Research found that a sandboxed build loses only Sparkle
and auto-scroll. Against that, a second channel means two purchase systems that don't share
purchases, a crossgrade path, two release pipelines and double QA. That cost doesn't fit a
side project with a fixed late-January 2027 submission. The store also brings discoverability for
the "bold, simple annotation" niche the incumbents are leaving.

## Considered and rejected

- **MAS plus a direct notarized build from day one** (the ScreenFloat model). It reaches people who
  avoid the store, but it doubles payments, licensing, releases and QA for little feature gain.
- **Dual-track compile flags** (`#if DIRECT`). Rejected for the same reason ADR 0009 gave: keeping
  two feature sets is a tax on every layer.
- **Setapp or other storefronts.** Each would be a second channel with its own SDK and pricing.

## When to reopen

Add a direct build only on a concrete signal: repeated requests from people who won't buy through
the store, or a must-have feature App Review blocks. Even then it would be the **same sandboxed
binary**, notarized, differing only in how it's sold and updated, never in features. Moving buyers
between channels would use a crossgrade that checks the store receipt.
