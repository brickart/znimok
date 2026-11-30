# PROTOTYPE · Onboarding window (#124)

Throwaway. It lives only on the `prototype/onboarding-window` branch and is never merged.

A sandboxed app (App Sandbox only, Hardened Runtime, Apple Development signature) with three
**structurally different** Onboarding windows on top of real plumbing:

| Variant | Idea | Size |
|---|---|---|
| **A · Sketchbook** | Everything on paper: a hand-drawn step rail, Playpen Sans headlines, sketched buttons. Goes past ADR 0013 on purpose (Onboarding owns the chrome). ⇧⌘5 shown greyed out as "soon". | 1080×700 |
| **B · Native + doodle** | Native window, type and buttons. The hand-drawn identity is one doodle per step in a paper band on top (ADR 0013 taken literally). ⇧⌘5 hidden. | 860×640 |
| **C · Stage** | A narrow checklist column (Snapzy's panel) and a big sketched "Mac screen" stage that *shows* each step. ⇧⌘5 greyed out on the stage. | 1200×740 |

Switch variants with the **PROTOTYPE** panel (← / →) or ⌘[ / ⌘]. The panel also shows the live state
and the log, and isn't part of the design. ⌘R resets Onboarding.

## Run

```sh
./build.sh run
```

The window is resizable only by variant. Return = Continue, Esc = Back (or Close on Welcome).

## The three sandbox questions

To get a clean Screen Recording state on this Mac first:
`tccutil reset ScreenCapture com.brickart.znymok.prototype.onboarding-window`. A clean VM is better.

**Q1: the child-process probe ("granted but needs a relaunch").** Go to Screen Recording → Continue →
allow it in System Settings. Watch the panel's `Q1 child probe` row. It should read `child exit 0` and
`needs relaunch: YES` without a relaunch, and the step should switch to Quit & Reopen. If the
child can't launch, or exits by signal, the probe doesn't work in the sandbox.

**Q2: the in-code relaunch.** Click Quit & Reopen. A new instance should start, log
`Q2 ✅ this instance was started by Quit & Reopen`, then `RESUMED at saved step`, and read
`Screen Recording: granted`, landing on Shortcuts.

**Q3: the Shortcut Choice registers the keys.** Each choice re-registers Carbon hotkeys (see the
panel's rows). On Key Test, press the keys with another app frontmost too. The log should show
`Q3 🔥 … reached the app`. With **Replace**, ⇧⌘3/4 only fire after you untick them in Keyboard Shortcuts
(the live rows should flip within ~1.5 s, no relaunch).

Also check: the Dock icon shows only while the window is open, Ready points at the real menu bar
icon, Reduce Motion swaps slides for fades, and closing early without Screen Recording doesn't mark
Onboarding complete (it reopens at the saved step).
