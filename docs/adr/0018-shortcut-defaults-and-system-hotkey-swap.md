# Shortcut defaults stay off Cmd+Shift+3/4 until Onboarding offers the Shortcut Choice

The Screenshot Shortcuts are **area** and **full screen**. Each can be rebound independently and
reset, but never cleared, and the menu's Take Screenshot always works as a fallback. A change applies
immediately.

During development the defaults are **Cmd+Shift+1** (area) and **Cmd+Shift+2** (full screen). With
Onboarding (Launch Polish), the defaults move to **Cmd+Shift+4** (area) and **Cmd+Shift+3** (full
screen), matching Apple's meaning of those keys, and not earlier. These are macOS **symbolic hot
keys**, handled by the system before any app-level hotkey, including the Carbon hotkeys
`ShortcutsLive` registers (ADR 0023). They only reach Znimok once the user turns off the system
bindings in System Settings, which Znimok cannot do programmatically (and App Review forbids an app
changing system behaviour itself, Guideline 2.5.9). Shipping those defaults without the onboarding
step that walks the user through it would leave a hotkey that silently does nothing.

So Onboarding's **Shortcut Choice** step offers three options:

1. **Replace macOS Screenshots** (pre-selected): Cmd+Shift+3/4, with a live row per system shortcut
   and a button that opens the Keyboard Shortcuts pane.
2. **Use alternative shortcuts**: Cmd+Shift+1/2, with no trip to System Settings.
3. **Custom**: the Shortcut Recorder for each action.

The **Key Test** then confirms the chosen keys reach Znimok. The same three options head Settings →
Shortcuts.

The conflict **can** be detected, though not from the registration result: `RegisterEventHotKey`
returns `OK` even while the system binding is on. Carbon's `CopySymbolicHotKeys()` lists the system
shortcuts with their enabled flag and works in the sandbox, so Znimok matches Cmd+Shift plus the key
code for 3 and 4. It drives the live rows, and a warning in Settings and the menu if the user later
turns a system shortcut back on. Reading `com.apple.symbolichotkeys` directly would need a temporary
sandbox exception and isn't used.

**Cmd+Shift+5** stays with macOS until Znimok's Capture Toolbar ships after launch. Repeat capture
(formerly Cmd+Shift+R) is dropped.

For the same reason, the Shortcut Recorder **accepts** reserved macOS combos (the screenshot and
Spaces shortcuts) **with a non-blocking warning** and a deep link to the system Keyboard Shortcuts
pane, rather than blocking them. Blocking would make the Cmd+Shift+3/4 swap impossible, and a user
who has already disabled the system shortcut should be allowed to take it.

A valid shortcut needs Cmd, Control or Option (Shift counts only alongside another of these).
Detecting conflicts with arbitrary other apps is out of scope.

## Amendments

- 2026-11-30, "First-run onboarding for the MAS build" (#119): the swap becomes a Shortcut Choice in
  Onboarding with three options, the conflict is detectable via `CopySymbolicHotKeys`, Cmd+Shift+5
  stays with macOS, and Repeat is dropped. If the takeover is cut (roadmap cut order), Onboarding
  ships without the Shortcut Choice step and Cmd+Shift+1/2 stay the defaults.
