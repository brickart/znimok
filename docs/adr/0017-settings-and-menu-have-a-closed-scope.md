# The Settings Window and Menu Bar Menu have a closed, deliberately small scope

**Menu Bar Menu** contains exactly Take Screenshot, Settings… (⌘,) and Quit Znimok. It is a
launcher, not a control panel. Check for Updates and Report a Bug live in the Settings Window's
About block, not in the menu.

**Settings Window** is one small native window. Its settings are a closed list:

- the Screenshot Shortcuts (Shortcut Recorder)
- launch at login
- Send crash reports (opt-out, ADR 0019)
- Clean Style (ADR 0015)
- the Auto-Save folder

and an About block with the name, version, Check for Updates… and Report a Bug….

Adding to this list needs a new ADR. Appearance, default styles, export formats or folders beyond
Auto-Save, filename templates, 1x/2x export, AI settings, history settings and advanced capture
options are out. In particular, **there is no setting that changes what Cmd+S does** (Auto-Save vs
the Save panel). Cmd+S always auto-saves and Cmd+Shift+S always opens Save As. Behaviour
preferences like that are the first step toward a settings dashboard, and they make shortcuts mean
different things on different machines.

We chose this because Znimok's appeal is a utility with opinions. Every setting is a decision we
push onto the user, plus a combination to test. When a preference is requested, the default answer
is a better default.
