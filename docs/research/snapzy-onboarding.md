# Snapzy onboarding: tricks and features worth learning

Research for Znymok, "Research · Snapzy onboarding: tricks and features worth learning" (#123),
which blocks the Onboarding prototype (#124). Done 2026-11-30.

Source: [duongductrong/Snapzy](https://github.com/duongductrong/Snapzy) at commit
`e60741f0b408af833ea3bb248d024c906622c6ce` (shallow clone, read only, nothing built or run).
Links below point at that commit. Tags: **[V]** read in the source, **[K]** from knowledge,
**[U]** not verified, test it before relying on it.


## TL;DR: what to borrow

1. **Resume at the saved step.** Write the step's raw value to UserDefaults on every transition,
   restore it in `init`, skip the Welcome when a step is saved, clear it on finish. This is exactly
   #119's "resume after Quit & Reopen". [V] ([state](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingState.swift#L77-L84), [save](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingState.swift#L192), [skip Welcome](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L41-L48), [clear](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L428-L432))
2. **Switch to `.regular` while Onboarding is open, back to `.accessory` on close.** The menu bar app
   gets a Dock icon and a ⌘Tab entry only while the window is up, so the user can't lose it. [V] ([show](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingWindowController.swift#L24-L52), [revert](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingWindowController.swift#L336-L343))
3. **A finale that points at the menu bar icon.** On "Start", the app icon flies from the window
   into the real status item, then a pill with the area shortcut drops below it for ~2.5 s. It
   answers "where did the app go?", the main first-run problem of a menu bar app. Adapt it to
   Znymok's Ready step, drawn Hand-Drawn style. [V] ([finale](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingWindowController.swift#L178-L237), [choreography](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingWindowController.swift#L575-L614))
4. **Return and Esc drive the whole flow.** Hidden `.defaultAction` and `.cancelAction` buttons map
   Return to Continue and Esc to Back (or Close on the first step). The footer shows a `esc` key cap
   with "Go back a step" or "Close onboarding", and Continue shows a `↩` key cap. [V] ([keys](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L332-L345), [hint text](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L297-L299))
5. **Live permission status without a button.** Re-check on `NSApplication.didBecomeActiveNotification`
   and also poll every 1.5 s until granted, then stop. The row flips to "Granted" by itself when the
   user comes back from System Settings. [V] ([permissions view](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingPermissionsView.swift#L103-L117), [timer](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingPermissionsView.swift#L216-L233))
6. **Live conflict rows by polling.** The older shortcuts step re-checks the system shortcuts every
   2 s while it's visible, so the warning clears as soon as the user unticks the box. Use the same
   loop with `CopySymbolicHotKeys` (plus `didBecomeActive`). [V] ([poll](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/OnboardingShortcutsView.swift#L205-L227))
7. **Detect "granted but needs a relaunch".** If `CGPreflightScreenCaptureAccess()` is false,
   Snapzy runs its own binary with `--check-screen-capture-granted`. A fresh process reads the new
   TCC state, so exit code 0 means "granted, relaunch needed". This lets the relaunch popup show only
   when it's needed. It's worth a spike in Znymok's sandboxed build. [V] code, [U] sandbox and MAS
   behaviour ([probe](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Capture/ScreenCaptureManager.swift#L216-L236), [subprocess](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Capture/ScreenCaptureManager.swift#L300-L345), [entry point](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/App/SnapzyApp.swift#L24-L28))
8. **Relaunch in code.** `NSWorkspace.openApplication(at: Bundle.main.bundleURL)` with
   `createsNewApplicationInstance = true`, then `NSApp.terminate`. Znymok's "Quit & Reopen" button
   can do the same. [V] ([relaunch](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Shared/Localization/AppLanguageManager.swift#L105-L116)), [U] in the sandbox
9. **A checklist with key caps beside each item.** Each step lists 1 to 3 tasks. The active task is
   bold, a done task gets a filled check, and key caps (`⇧ ⌘ 4`) sit at the right of the row. This
   fits Znymok's Key Test and Shortcut Choice rows. [V] ([row](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingInstructionPanel.swift#L230-L290), [keycap](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/DesignSystem/SnapzyKeycapView.swift#L10-L59))
10. **Reduce Motion everywhere, and a menu item to replay Onboarding.** Every animation has a
    Reduce Motion branch (fade instead of travel). "Restart Onboarding" sits in the status menu and
    in Settings. [V] ([motion prefs](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/DesignSystem/SnapzyMotionSpec.swift#L87-L108), [menu item](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/App/AppStatusBarController.swift#L596-L605), [action](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/App/AppStatusBarController.swift#L1144-L1152))

**Skip:** reading `com.apple.symbolichotkeys` (needs a temporary sandbox exception), the mock
System Settings window with toggles that "resolve" conflicts, the Liquid Glass and aurora look, the
three-permission grid, the in-window language picker, and synthesized sound cues.

## Challenges to #119 decisions

None of these overturns a decision. They are things to watch.

- **Snapzy isn't sandboxed or on the MAS**, so none of its permission or shortcut code proves
  anything for Znymok's build. `ENABLE_APP_SANDBOX = NO`, Developer ID plus notarization, and the
  README says so. [V] ([pbxproj](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy.xcodeproj/project.pbxproj#L488), [README](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/README.md#L219))
- **Snapzy asks for permissions last (step 4), after the demos.** Its demos are pure SwiftUI mocks,
  so they work before anything is granted. Znymok's order (Screen Recording 2nd, before the Shortcut
  Choice) is still right, because the Key Test and a real first capture need the permission and the
  relaunch. Worth keeping in mind: a mock demo *before* the permission would make the explainer
  more concrete. #119 has no demo step, so this would add scope. [V] ([steps](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingStep.swift#L89-L100))
- **Snapzy shows the conflict as fixable from inside the app.** Its stage has a fake System Settings
  window with toggles and a "Resolve All" chip that just flips local state. The real System
  Settings isn't touched, so 2.5.9 isn't broken, but a reviewer or user could read it as "this app
  changes my shortcuts". It also lets a user "resolve" without changing anything. Znymok's live rows
  read from `CopySymbolicHotKeys` are more honest. Keep them. [V] ([mock wiring](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Mockups/SnapzyMockShortcutsView.swift#L38-L52), [state](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingState.swift#L373-L390))
- **No Key Test equivalent.** Snapzy never checks that a real key press reaches the app (see the
  Interactive demo section). Znymok's Key Test is a real step up, not a copy.

## Interactive demo

**What it does.** The right column is a cropped "MacBook screen" with a fake menu bar and three
desktop "Spaces": Notes (Capture), Finder (Recording), System Settings (Shortcuts). Changing step
swipes between Spaces with a Mission Control-style 3D tilt and scale. On the Capture step a banner
says **"Press ⇧⌘4 or Click to Capture"**. Clicking it dims the desktop to 34% black, animates a
dashed selection rectangle over the note's text with a live `W × H px` badge and a crosshair,
"captures" after ~1 s with a white flash and a shutter sound, then shows a mock Quick Access card,
which opens a mock Annotate window. [V]
([area capture view](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Mockups/SnapzyMockAreaCaptureView.swift#L36-L124), [auto selection](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Mockups/SnapzyMockAreaCaptureView.swift#L257-L268), [flash](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingState.swift#L217-L237), [banner string](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Shared/Localization/L10n.swift#L2337-L2341))

**How it's built.** Pure SwiftUI, no screenshots or video. The Notes window is drawn from SF
Symbols, `Text` and gradients (the only image asset is the brand mark). The "frozen" screen is a
dark overlay plus a redraw of the note's text inside the selection (`SnapzyMockSelectionCutout`), so
the selection looks bright on the dimmed desktop. A stage enum per step (`readyToCapture →
selectingArea → quickAccessFloating → annotateWindowOpen`) drives everything. The Spaces deck is
an `Animatable` `ViewModifier` with offset, scale, `rotation3DEffect` and `accessibilityHidden` for
off-screen Spaces. [V]
([state enums](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingState.swift#L45-L58), [cutout](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Mockups/SnapzyMockAreaCaptureView.swift#L284-L326), [Spaces deck](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingMockHost.swift#L78-L96), [parallax](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingMockHost.swift#L211-L283))

**The "Press ⇧⌘4" half isn't wired.** I found no key handler that calls `simulateAreaCapture()`.
Only the banner button and the left-column prompt card call it. Pressing ⇧⌘4 goes to whatever owns
it (macOS or Snapzy's real hotkey). The copy promises more than the code does. [V]
([prompt card](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingInstructionPanel.swift#L146-L208))

**Znymok: Skip the full demo, Borrow two pieces.** A full fake desktop with Spaces is big work,
#119 has no demo step, and Hand-Drawn (ADR 0013) points at sketched illustrations, not a
photoreal macOS replica. Borrow (a) **the stage enum per step**, a clean pattern for Welcome →
Ready, and (b) **the dim plus redrawn cutout plus size badge** as a small sketched animation on the
Welcome or Ready step if we want "show, don't tell". The Key Test does the confirming with real key
presses, which Snapzy lacks.

## Layout and chrome

- **Window.** Borderless, resizable `NSWindow` subclass (`canBecomeKey` overridden), clear
  background, `NSHostingView` with a continuous corner radius layer, dark appearance forced, movable
  by background. The size is 92% of the visible screen, clamped to **1060×720 min, 1280×826 max**,
  re-clamped on resize and on screen change. It opens with a 98%→100% scale and fade, and closes
  with a fade. [V] ([makeWindow](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingWindowController.swift#L271-L308), [frame](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingWindowController.swift#L84-L99), [metrics](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/DesignSystem/SnapzyGlassTokens.swift#L108-L125))
- **Background.** A custom "glass" backdrop of stacked linear and radial gradients
  (`SnapzyGlassWindowBackdrop`), plus `.ultraThinMaterial` on small pills. It isn't an
  `NSVisualEffectView` behind the window. [V] ([glass surface](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/DesignSystem/SnapzyGlassSurface.swift#L129-L168))
- **Layout.** A header (brand, centred step rail, language and close on the right), then two
  columns: a 420 pt instruction rail (title, lede, checklist, "demo" prompt card, tip, `esc` hint)
  and the stage, with a floating Skip | Continue bar at the bottom right. The Permissions step
  switches to a wide single column. [V] ([root view](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L54-L260))
- **Step rail (1 Capture · 2 Recording · 3 Shortcuts · 4 Permissions).** Numbered beads joined by a
  track. Each bead is a button that jumps to that step. VoiceOver reads "N. Title" with `.isSelected`
  on the current one. Transitions slide in the travel direction, and a longer jump slides further.
  [V] ([rail](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingStepRail.swift#L32-L56), [transition](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L155-L168))
- **Skip / Continue.** Continue is disabled until the step's checklist is complete. Skip is always
  there, except on the last step. [V] ([action bar](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L315-L330))
- **Language picker.** A `Menu` in the header that re-renders onboarding strings live. The choice
  is committed on finish and triggers a relaunch if needed. [V] ([picker](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingChrome.swift#L94-L164), [controller](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Managers/OnboardingLocalizationController.swift#L39-L54))
- **Extras.** A long animated Welcome (aurora, word-by-word headline, the logo flies into the
  header icon), and sound cues for steps, ticks and the shutter, gated by the app's `playSounds`
  setting. [V] ([welcome](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingWelcome.swift), [audio gate](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Managers/SnapzyOnboardingWelcomeAudio.swift#L50))

**Znymok:**
- **Adapt** the window recipe (a borderless or titled window, size as a fraction of the screen with
  min/max clamps, re-clamp on screen change). The "big and confident" feel comes mostly from the
  size (1060–1280 pt wide) and generous gutters (36 pt), not from glass. A smaller window is fine
  for Znymok's 5 short steps, but don't go dialog-sized.
- **Borrow** the step rail as a structure (numbered, clickable for visited steps, VoiceOver label),
  drawn Hand-Drawn.
- **Borrow** Return/Esc and the `esc` hint, and **Borrow** "Continue disabled until done" only
  where #119 needs it. Screen Recording must not gate (5.1.1(iv): the window can always close, and
  nothing re-asks), so there Continue stays enabled.
- **Skip** the glass backdrop, the aurora Welcome and the sounds (Hand-Drawn identity, ADR 0013).
- **Skip** the language picker. Znymok has no localization decision, and the relaunch it forces is
  one more relaunch on top of Screen Recording's.

## Shortcuts step

- **Detection.** `SystemScreenshotShortcutManager` reads the `AppleSymbolicHotKeys` dictionary from
  `com.apple.symbolichotkeys` via `UserDefaults(suiteName:)`, with `CFPreferencesCopyAppValue` as
  a fallback. It checks IDs 28/29 (area, save and copy), 30/31 (screen), 184 (⌘⇧5 options), reads
  each entry's `enabled` flag and its key and modifier parameters, and compares them with Snapzy's
  shortcut. If the file can't be read it assumes **no** conflict, so the user isn't nagged. This
  needs the entitlement
  `com.apple.security.temporary-exception.shared-preference.read-only = com.apple.symbolichotkeys`.
  [V] ([manager](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Shortcuts/SystemScreenshotShortcutManager.swift#L27-L112), [read](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Shortcuts/SystemScreenshotShortcutManager.swift#L157-L188), [match](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Shortcuts/SystemScreenshotShortcutManager.swift#L267-L302), [entitlements](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Snapzy.entitlements#L15-L18))
- **Deep link.** `x-apple.systempreferences:com.apple.Keyboard-Settings.extension?Screenshots`,
  then `com.apple.preference.keyboard?Shortcuts`. Small bug: the loop returns after the first
  `URL(string:)`, which always succeeds, so the fallbacks never run. [V] ([open](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Shortcuts/SystemScreenshotShortcutManager.swift#L126-L152))
- **Choices offered.** In the current onboarding (step 3) there is **no choice**. Snapzy assumes
  ⇧⌘3/4/5 and tells the user to untick them: "Go to System Settings > Keyboard > Keyboard
  Shortcuts > Screenshots to uncheck ⇧⌘3, ⇧⌘4, and ⇧⌘5". The older splash flow had Accept/Decline
  for "Set as default screenshot tool?". [V] ([strings](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Shared/Localization/L10n.swift#L2008-L2032), [legacy view](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/OnboardingShortcutsView.swift#L40-L80))
- **Live status in the new step is mocked.** Conflicts are reset to `true` on entering the step,
  and only the mock toggles or "Resolve All" clear them. The real check runs only in Settings and
  in the legacy view, which polls every 2 s. [V] ([reset](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingState.swift#L205-L209), [legacy poll](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/OnboardingShortcutsView.swift#L205-L227))
- **Confirming that keys work.** There is no real test. The stage's ⇧⌘3/4/5 buttons only play a
  flash when *clicked*. [V] ([mock buttons](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Mockups/SnapzyMockShortcutsView.swift#L80-L90))
- **Possible gap:** I found no call that enables global shortcuts in the new onboarding path.
  `KeyboardShortcutManager.enable()` is called only from Settings, the config importer and the
  legacy splash's Accept, and `shortcutsEnabled` has no registered default. [V] grep, [U] runtime
  effect ([manager init](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Shortcuts/KeyboardShortcutManager.swift#L828-L835)).

**Znymok:** **Skip** the plist read and the entitlement. ADR 0018 and 0023 already chose
`CopySymbolicHotKeys`, which needs no exception. **Borrow** the ID list (28–31, and 184 for ⌘⇧5)
and the "can't read → don't nag" fallback. **Borrow** polling with `didBecomeActive` for the live
rows. **Borrow** the deep link URL, with a real fallback (try opening and check the `Bool` result).
**Skip** the mock Settings window. Znymok's 3-option Shortcut Choice plus the Key Test is already
more complete than Snapzy's step.

## Permissions step

- **Order.** Step 4 of 4, after three demo steps. Three cards in a grid: **Screen Recording**
  (required), **Save Location** (required, a folder picker), **Accessibility** (optional). A privacy
  band follows ("You trigger every capture", "100% On-Device & Private", "Undo anytime in
  Settings"). [V] ([grid](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingPermissionsView.swift#L32-L101))
- **Wording.** Title "Permissions & Privacy". The Screen Recording promise is "Captures your
  displays, windows, and selections with pixel precision", with three assurances: "Captures only
  when you invoke a shortcut or action." / "No background streaming or hidden recording." / "OCR
  text extraction runs completely on-device." The button is "Allow Screen Recording…". Subtitle
  note: "Take them all or take some — you can adjust permissions in System Settings anytime." [V]
  ([strings](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Shared/Localization/L10n.swift#L2040-L2152), [privacy band strings](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Shared/Localization/L10n.swift#L2219-L2252))
- **Request.** First `CGPreflightScreenCaptureAccess`, then `SCShareableContent.current` (the
  prompt on 13–14), then `CGRequestScreenCaptureAccess()`, and if that's false it opens
  `Privacy_ScreenCapture` itself. [V] ([request](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Services/Capture/ScreenCaptureManager.swift#L238-L283))
- **Detecting a grant.** `checkPermission()` on appear, on `didBecomeActive`, and every 1.5 s until
  granted, plus the child-process probe for "granted on disk, this process is stale". [V]
- **Relaunch.** It doesn't relaunch at grant time. At **finish**, if
  `requiresRelaunchToActivate` (or a language change) is set, it sets a "skip splash once" flag and
  relaunches itself in code, then the finale is skipped. [V] ([finish](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L428-L448))
- **Sandbox / MAS.** Neither. Developer ID, Hardened Runtime, not sandboxed. The entitlements file
  even carries temporary exceptions, which are meaningless without the sandbox. [V]

**Znymok:** **Adapt** the wording style: a one-line promise plus three short assurances, and a
"you trigger every capture / nothing leaves the Mac / undo in System Settings" band. It fits a
neutral 5.1.1(iv) explainer, as long as the only button is Continue (#119) rather than
"Allow…". **Borrow** live detection (`didBecomeActive` plus a short poll) and the "relaunch
needed" signal, so the relaunch popup appears exactly when needed. **Skip** the extra request
steps: #119 decided a single `CGRequestScreenCaptureAccess()`, and opening the pane after a denial
would be "re-asking". **Skip** the Save Location and Accessibility cards: Znymok has one
permission (ADR 0023). **Note:** Snapzy relaunches at the end, Znymok right after the grant. Either
works. Znymok's order is needed because the Key Test comes after.

## Tricks

- **Step persistence across relaunch:** see TL;DR 1. The arriving step's state is reset before it
  slides in, so a resumed step starts clean. [V] ([transition](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingState.swift#L172-L193))
- **First launch detection:** a single `onboardingCompleted` Bool. When it's false, the startup
  path opens the Onboarding window instead of the splash. "Restart Onboarding" clears it and posts a
  notification. [V] ([gate](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Splash/SplashWindow.swift#L102-L108), [flag](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/OnboardingFlowView.swift#L10-L22), [keys](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Preferences/Models/PreferencesKeys.swift#L13-L17)).
  Closing the window at any point (close button, Esc on step 1) also counts as completed. [V]
  ([finish](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L428-L432)) **Znymok: Adapt.** Closing early
  should *not* mark completion if Screen Recording is missing, because #119 reopens Onboarding at
  that step on the next capture.
- **Activation policy toggle:** see TL;DR 2. There is no `LSUIElement` in Info.plist. [V]
- **Finale into the menu bar:** see TL;DR 3. It uses a non-activating, click-through `NSPanel`
  above the status window level, gets the status item's screen frame, and is skipped when a
  relaunch is pending. [V] ([overlay](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingWindowController.swift#L379-L423))
- **Accessibility:** Reduce Motion is honoured (system setting or override), off-screen Spaces are
  `accessibilityHidden`, the rail has labels and a selected trait, and the close and language
  buttons are labelled. Gap: checklist markers are hidden from VoiceOver, so a row doesn't say
  "done". Znymok should add an accessibility value. [V] ([marker](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/Components/SnapzyOnboardingInstructionPanel.swift#L271-L289))
- **Performance:** text columns are `.drawingGroup()`'d during page transitions, and the Welcome
  pre-mounts step 1 behind itself so the first click doesn't stall. These are nice-to-haves for
  later. [V] ([root view](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/Snapzy/Features/Onboarding/SnapzyOnboardingView.swift#L125-L183))
- **Tests:** unit tests cover the step state machine (progression, navigation, conflict
  resolution). This is a good model for the #124 prototype's state. [V] ([tests](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/SnapzyTests/Features/Onboarding/SnapzyOnboardingStateTests.swift))
- **Docs are stale:** `docs/APP_LIFECYCLE.md` describes the old splash flow (language → permissions
  → configAccess → shortcuts → diagnostics), but the code routes first launch to the new 4-step
  window. Trust the code over the docs. [V] ([doc](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/docs/APP_LIFECYCLE.md#L78-L96))

## License

**BSD 3-Clause**, © 2026 Trong Duong Duc. [V] ([LICENSE](https://github.com/duongductrong/Snapzy/blob/e60741f0b408af833ea3bb248d024c906622c6ce/LICENSE))

- We may copy and adapt code, in a commercial and closed-source MAS app included.
- Conditions: keep the copyright notice, the license text and the disclaimer with any copied
  source. For a binary, reproduce them in the docs or other materials (an "Acknowledgements"
  screen in Settings or About, or a licenses file in the bundle).
- We may not use the author's or contributors' names to endorse or promote Znymok without
  permission. No "inspired by Snapzy" in marketing unless agreed.
- Ideas, structure and techniques (everything in the TL;DR) need no attribution. Credit in a source
  comment is still a good habit if we follow a pattern closely.
- Likely copy candidates, all small: the symbolic hot key ID table, the window size-clamping
  helpers, the child-process permission probe. Anything copied gets the BSD header and an
  Acknowledgements entry.

## Open questions

- [U] Does the child-process TCC probe (TL;DR 7) work in a sandboxed MAS build? The child inherits
  the sandbox, and App Review may question a self-spawn. Test in the #124 spike.
- [U] Does `NSWorkspace.openApplication` with `createsNewApplicationInstance` relaunch reliably
  from the sandbox, and does the new instance see the grant? Test on macOS 14, 15, 26 and 27.
- [U] Is Snapzy's global hotkey really off after the new onboarding (Shortcuts step, last bullet)?
  It only matters as a warning: Znymok's Shortcut Choice must *register* the chosen keys, not just
  display them.
