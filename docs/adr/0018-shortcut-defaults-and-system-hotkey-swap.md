# Shortcut defaults stay off Cmd+Shift+3/4/5 until onboarding can disable the system bindings

The Screenshot Shortcuts default to **Cmd+Shift+1** (area), **Cmd+Shift+2** (full screen) and
**Cmd+Shift+R** (repeat). Each can be rebound independently and reset, but never cleared, and the
menu's Take Screenshot always works as a fallback. A change applies immediately.

At Public Launch the defaults move to **Cmd+Shift+3/4/5** to replace Apple's screenshot tool, and
not earlier. These are macOS **symbolic hot keys**, handled by the system before any app-level hotkey,
including the Carbon hotkeys `ShortcutsLive` registers (ADR 0023). Registration even succeeds while the
system bindings are on, so Znymok can't detect the conflict. They only reach Znymok once the user turns off the system bindings
in System Settings, which Znymok cannot do programmatically. Shipping those defaults without the
onboarding step that walks the user through it would leave a hotkey that silently does nothing.

For the same reason, the Shortcut Recorder **accepts** reserved macOS combos (the screenshot and
Spaces shortcuts) **with a non-blocking warning** and a deep link to the system Keyboard Shortcuts
pane, rather than blocking them. Blocking would make the eventual Cmd+Shift+3/4/5 swap impossible,
and a user who has already disabled the system shortcut should be allowed to take it.

A valid shortcut needs Cmd, Control or Option (Shift counts only alongside another of these).
Detecting conflicts with arbitrary other apps is out of scope.
