# Research · Sandbox feasibility of every current and roadmap feature

Ticket: [#107](https://github.com/brickart/znymok/issues/107) (parent #106, blocks #111).
Researched 2026-11-18 against the macOS 27.0 SDK headers, Apple developer documentation, the App
Review Guidelines, Apple Developer Forums answers from Apple DTS / Frameworks engineers, and the
source of `sindresorhus/KeyboardShortcuts` at commit `772133d` (2026-09-12).

**Confidence labels.** **Verified**: a primary source says so, and it's quoted or linked below.
**Inferred**: follows from primary sources but no source says it outright. **Unverified**: no
primary source found, so a prototype is needed before relying on it.

## Feasibility table

"MAS" = sandboxed and accepted by App Review. The App Sandbox and App Review are separate gates:
some APIs work technically inside the sandbox but still get rejected in review.

| Feature | MAS verdict | API | Entitlement | TCC permission | Why |
|---|---|---|---|---|---|
| Global hotkeys (today: `CGEventTap` `.defaultTap`) | **Blocked as built** | `CGEvent.tapCreate(.defaultTap)` | — | Accessibility | Today's tap asks for Accessibility. DTS: Accessibility-gated APIs "are not compatible with the App Sandbox". App Review rejects Accessibility use for non-accessibility purposes under 2.4.5. |
| Global hotkeys (alternative) | **Works** | Carbon `RegisterEventHotKey` (via KeyboardShortcuts) | none | **none** | Not deprecated in the macOS 27 SDK. KeyboardShortcuts is "fully sandboxed and Mac App Store compatible" and causes no permission dialogs. Since macOS 15.0, Option-only and Option+Shift combos are refused; 15.2 fixed this. |
| Several hotkeys at once | **Works** | one `RegisterEventHotKey` per combo, each with its own `EventHotKeyID` | none | none | KeyboardShortcuts registers one hot key per `Name` with an incrementing ID. |
| Hotkey consumed (not leaked to the frontmost app) | **Works (inferred)** | Carbon hot key event | none | none | No Apple doc states it. Carbon hot keys arrive as `kEventHotKeyPressed`, not as a key-down to the focused app. Confirm in a prototype. |
| ⌘⇧3/4/5 after the user disables the system bindings | **Unverified** | `RegisterEventHotKey` | none | none | KeyboardShortcuts only treats a symbolic hot key as taken while it's *enabled* (`kHISymbolicHotKeyEnabled`). No source confirms delivery once it's off. A sandboxed app also can't turn the bindings off itself, because changing other apps' preferences is a restricted activity. Deep-linking to Settings is fine. |
| Shortcut Recorder without Accessibility | **Works** | `NSEvent.addLocalMonitorForEvents` (own app's events only) | none | none | KeyboardShortcuts' Recorder uses a local monitor (`RecorderCocoa.swift`). Apple's docs gate only *global* key monitoring. |
| Region, full-screen and window capture | **Works** | `SCScreenshotManager.captureImage` + `SCShareableContent` / `SCContentFilter` (macOS 14) | none | Screen Recording | ScreenCaptureKit is the API Apple tells developers to migrate to. Its older alternatives (`CGWindowListCreateImage`, `CGDisplayStream`) now trigger alerts. |
| Hover-highlight the window under the cursor | **Works (inferred)** | `SCShareableContent.windows` frames + mouse position inside Znymok's own overlay window | none | Screen Recording (already held) | No Accessibility needed when picking whole windows. Snapping to UI *elements* inside a window would need the AX API, which is blocked. |
| Sequoia+ periodic Screen Recording re-prompt | **Same in both builds** | — | — | — | It's an OS behaviour, not a sandbox one. Apple's 15.1 note: "fewer" prompts for apps used regularly. The monthly figure comes from the press, not Apple. |
| Global mouse-click tracking (auto-zoom) | **Works (inferred), no permission** | `NSEvent.addGlobalMonitorForEvents` for mouse types, or a `.listenOnly` `CGEventTap` for mouse types, or `SCStreamConfiguration.showMouseClicks` (15.0) for drawn clicks only | none | none for mouse events (keyboard would need Input Monitoring) | Apple's docs and header gate only *key* events behind Accessibility or assistive access. Mouse events have no stated gate. Test on a clean VM. |
| Scrolling capture: the user scrolls, Znymok stitches | **Works (inferred)** | repeated `SCScreenshotManager` frames + image stitching; optional mouse-only scroll-wheel listen (no permission) | none | Screen Recording | Needs only capture and stitching. The handoff says Xnip (on the MAS, with scrolling capture) works this way. **Unverified:** I couldn't find a Xnip page that confirms manual scrolling. |
| Scrolling capture: auto-scroll (roadmap Layer 9) | **Blocked by App Review** (works in the sandbox technically) | `CGEvent.post` scroll-wheel events | none | Accessibility (`PostEvent`) | DTS: `PostEvent` *is* sandbox-compatible but appears to users as Accessibility. App Review has rejected `CGEvent.post` apps under 2.4.5 for "Accessibility features ... for non-accessibility purposes". |
| Auto-save folder | **Works** | `NSOpenPanel` once → `URL.bookmarkData(options: .withSecurityScope)` → `startAccessingSecurityScopedResource()` | `com.apple.security.files.user-selected.read-write` (+ `com.apple.security.files.bookmarks.app-scope`, **unverified**: Apple's page for that key returned 404) | none | This is the documented sandbox pattern. Alternative: a standard folder entitlement such as `files.downloads.read-write`. |
| One-off ⌘⇧S save | **Works** | `NSSavePanel` | `files.user-selected.read-write` | none | Powerbox grants access to whatever location the user picks. |
| Drag-out of the editor | **Works (inferred)** | `NSFilePromiseProvider` or an `NSPasteboardWriting` file URL from the container | none | none | The receiving app writes the file or reads it. The sandbox restricted list doesn't cover drag sources. |
| Clipboard (write) | **Works** | `NSPasteboard.general` | none | none | Not on the sandbox's restricted list. **Auto-paste** (synthesised ⌘V) is blocked by App Review: same rejection as auto-scroll. |
| Video: screen + system audio | **Works** | `SCStream` with `SCStreamConfiguration.capturesAudio` (13.0) | none | Screen & System Audio Recording | Same TCC pane as screenshots. Guideline 2.5.14 requires a clear recording indicator. |
| Video: microphone | **Works** | `SCStreamConfiguration.captureMicrophone` (15.0) or `AVCaptureDevice` | `com.apple.security.device.audio-input` (Xcode's sandbox "Audio Input" checkbox; Apple also lists `device.microphone`) | Microphone + `NSMicrophoneUsageDescription` | Standard sandbox hardware entitlement. |
| Video: webcam | **Works** | `AVCaptureSession` | `com.apple.security.device.camera` | Camera + `NSCameraUsageDescription` | Standard sandbox hardware entitlement. Presenter Overlay works automatically with ScreenCaptureKit + camera. |
| Vision OCR | **Works** | `VNRecognizeTextRequest` (10.15) / `RecognizeTextRequest` (15.0) | none | none | Runs on-device on a `CGImage` the app already holds. |
| Foundation Models (macOS 26) | **Works** | `SystemLanguageModel` (macOS 26.0) | none | none | On-device. Check availability: needs an Apple Intelligence-capable device and region, which ADR 0005 already gates. |
| Sentry crash reporting | **Works (inferred)** | sentry-cocoa over HTTPS | `com.apple.security.network.client` | none | Apple: the outgoing-connections entitlement allows client sockets. Sentry writes crash files to the container's caches directory. Opt-in consent covers 5.1.1(ii). |
| Launch at login | **Works, opt-in only** | `SMAppService.mainApp.register()` (13.0) | none | user approval in Login Items | Guideline 2.4.5(iii): no auto-launch "without consent". It must default to off. |
| Open a prefilled GitHub issue URL | **Works (inferred)** | `NSWorkspace.shared.open(url)` | none (`network.client` isn't needed: the browser does the request) | none | Not on the sandbox restricted list. |
| Sparkle auto-update | **Blocked in MAS** | — | — | — | 2.4.5(vii): "must use the Mac App Store to distribute updates". Compile it out of the MAS build. |
| TestFlight for macOS beta | **Works, sandbox required** | App Store Connect upload | App Sandbox (`com.apple.security.app-sandbox`) | — | Up to 100 internal and 10,000 external testers, public links, 90-day builds. The first external build needs Beta App Review. Upload rejects unsandboxed binaries (ITMS-90296). |

## Findings that drive "MAS only vs MAS + direct build"

1. **The hotkey isn't a blocker; the current implementation is.** Carbon `RegisterEventHotKey`
   isn't deprecated in the macOS 27 SDK header. KeyboardShortcuts uses it with no permission
   prompt, inside the sandbox, on the MAS. Moving to it would also *remove* the Accessibility
   permission from the direct build, cutting first-run setup to one TCC grant (Screen Recording).
   ADR 0005 rejected Carbon for being legacy and a dependency. That doesn't hold up: there's no
   modern replacement ("Apple never shipped modern replacements for... registering global keyboard
   shortcuts"), and the call is about 30 lines without the library. The open risk is ⌘⇧3/4/5
   delivery after the user disables the system bindings, which is unverified and needs a prototype.
2. **Auto-scroll scrolling capture and auto-paste are the real MAS blockers. The blocker is App
   Review, not the sandbox.** ADR 0009 says the sandbox forbids synthetic scroll events. DTS says
   the opposite: `CGEvent.post` (`PostEvent`) *is* sandbox-compatible. But that permission appears
   to users as Accessibility, and App Review has rejected such apps under 2.4.5, telling one
   developer to "remove Accessibility usage for non-accessibility purposes". Treat it as blocked for
   the MAS. User-driven scroll-and-stitch is the sandbox-legal alternative.
3. **Everything else on the roadmap works in the sandbox**, with standard entitlements: capture,
   window pick, video with mic, system audio and webcam, OCR, Foundation Models, export (bookmarked
   folder, save panel, drag-out, clipboard), Sentry, launch at login. Global mouse-click tracking
   for auto-zoom needs no permission for mouse events, though that's inferred from the docs and
   needs a clean-VM test.
4. **A dual build costs little and is mostly compile flags.** The MAS build needs: sandbox +
   `user-selected.read-write` + `network.client` + mic and camera entitlements, Sparkle compiled
   out, launch at login off by default, and auto-scroll compiled out (manual scrolling kept).
   The direct build can keep Sparkle and auto-scroll. Accessibility would be requested only when
   auto-scroll is first used.
5. **TestFlight forces the sandbox now.** A TestFlight friends beta means shipping the MAS-shaped
   build first. TestFlight would provide the invite list, updates and crash reports that ADR 0009
   built by hand. The Screen Recording re-prompt hits both channels equally, so it doesn't favour
   either.

## Detail and sources

### Hotkeys

- **Current code** (`apps/macos/znymok/Shortcuts/Live/ShortcutsLive.swift`): a `.cgSessionEventTap`,
  `.defaultTap` keyboard tap that returns `nil` to consume the matched key. The app gates it on
  `AXIsProcessTrusted()` (`Permissions/Core/PermissionSetup.swift`).
- **DTS on TCC services** (Quinn, Mar 2026,
  <https://developer.apple.com/forums/thread/820594>): "`PostEvent` — ... `CGEvent.post(tap:)`";
  "`ListenEvent` — ... a CG event tap"; "Both `PostEvent` and `Accessibility` map to
  Accessibility. `ListenEvent` maps to Input Monitoring." "The APIs gated by the `Accessibility`
  privileged are not compatible with the App Sandbox. The APIs gated by the other two privileges
  _are_ compatible with the App Sandbox." Footnote: `NSEvent.addGlobalMonitorForEvents` "requires
  the `Accessibility` privilege".
- **DTS on Accessibility in the sandbox** (Quinn, Apr 2025,
  <https://developer.apple.com/forums/thread/780626>): "It's not possible for a sandboxed app to use
  the Accessibility privilege [without temporary exception entitlements]." Input Monitoring via
  `CGEventTap` "is" possible. Also <https://developer.apple.com/forums/thread/707680> (2022): Input
  Monitoring "is easily available to sandboxed apps, and even apps published on the Mac App Store".
- **Can a sandboxed `.defaultTap` keyboard tap consume keys with only Input Monitoring?**
  **Unverified.** No DTS answer separates `.defaultTap` from `.listenOnly`. The current code fails
  `tapCreate` until Accessibility is granted, which suggests an active keyboard tap needs more than
  Input Monitoring. In any case a key-*listening* tap (Input Monitoring) cannot stop the key from
  reaching the frontmost app, so it doesn't solve the leak ADR 0005 fixed.
- **`RegisterEventHotKey`**: in the macOS 27.0 SDK (`HIToolbox.framework/Headers/CarbonEvents.h`)
  it's marked `AVAILABLE_MAC_OS_X_VERSION_10_0_AND_LATER` with no deprecation. Guideline
  2.4.5(viii) bans "deprecated" technologies, and this one isn't deprecated. The header says one
  combination per app; multiple apps may register the same one unless `kEventHotKeyExclusive` is
  passed.
- **KeyboardShortcuts** (<https://github.com/sindresorhus/KeyboardShortcuts>): the README says
  "It's fully sandboxed and Mac App Store compatible." FAQ: "Does this package cause any permission
  dialogs? No." It "Works when NSMenu is open". Source checked at `772133d`:
  - `HotKey.swift`: `RegisterEventHotKey(...)` with signature `SSKS` and per-hot-key IDs, plus
    `InstallEventHandler` on `GetEventDispatcherTarget()`. While a menu is tracking, it switches to
    local `NSEvent` monitors.
  - `HotKey.swift` `systemShortcuts`: `CopySymbolicHotKeys`, filtered by `kHISymbolicHotKeyEnabled`.
    A disabled system binding doesn't count as a conflict.
  - `Recorder.swift`: "Since macOS 15, for sandboxed apps, it's no longer possible to specify the
    `Option` key without also using `Command` or `Control`." `Shortcut.swift` limits that check
    to sandboxed apps on 15.0–15.1.
  - `RecorderCocoa.swift`: the recorder uses `LocalEventMonitor` (`NSEvent.addLocalMonitorForEvents`),
    so it needs no permission.
- **Sequoia Option-modifier restriction** (<https://developer.apple.com/forums/thread/763878>):
  Frameworks Engineer, Sep 2024: "an intentional change in macOS Sequoia to limit the ability of
  key-logging malware ... macOS Sequoia now requires that a hotkey registration use at least one
  modifier that is not shift or option." Nov 2024: "addressed in macOS 15.2 Beta 2". Znymok's
  ADR 0018 rule (Cmd, Control or Option required) is compatible except for Option-only combos on
  15.0/15.1.
- **System bindings for ⌘⇧3/4/5**: the sandbox restricted list includes "Accessing or modifying
  preferences in other apps" (<https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox>).
  So the user must turn them off in System Settings, exactly as ADR 0018 plans. Guideline 2.4.4
  forbids requiring system-setting changes "unrelated to the core functionality". This one is
  related, so an onboarding deep link should be fine (**inferred**).

### Capture

- ScreenCaptureKit: `SCScreenshotManager` (macOS 14.0), `SCShareableContent` (12.3),
  `SCContentSharingPicker` (14.0; "Avoid creating your own sharing picker").
  <https://developer.apple.com/documentation/screencapturekit/scscreenshotmanager>,
  <https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker>.
  WWDC23 "What's new in ScreenCaptureKit" (<https://developer.apple.com/videos/play/wwdc2023/10136/>)
  introduces both. Whether the system picker avoids the Screen Recording prompt is **unverified**.
- macOS 15 release notes
  (<https://developer.apple.com/documentation/macos-release-notes/macos-15-release-notes>):
  "Applications utilizing deprecated APIs for content capture such as `CGDisplayStream` &
  `CGWindowListCreateImage` can trigger system alerts ... Developers need to migrate to
  `ScreenCaptureKit` and `SCContentSharingPicker`."
- `com.apple.developer.persistent-content-capture` (14.4) is for VNC apps only and requires an
  Apple request form. It isn't a way to avoid the re-prompt for a screenshot tool
  (<https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.persistent-content-capture>).
- **Periodic re-prompt.** The only primary statement found is Apple's 15.1 note, as reported by
  [MacRumors](https://www.macrumors.com/2024/10/07/apple-screen-recording-popup-update/): fewer
  prompts for apps users "regularly use". The weekly-then-monthly history comes from
  [9to5Mac](https://9to5mac.com/2024/08/14/macos-sequoia-screen-recording-prompt-monthly/) and
  [TidBITS](https://tidbits.com/2024/08/19/apple-reduces-excessive-sequoia-permission-requests-shifts-to-monthly)
  (secondary). Apple's support page
  (<https://support.apple.com/guide/mac-help/mchld6aa7d23/mac>) doesn't mention it. Nothing
  suggests it depends on the sandbox.

### Mouse tracking (auto-zoom)

- `NSEvent.addGlobalMonitorForEvents` docs: "Key-related events may only be monitored if
  accessibility is enabled or if your application is trusted for accessibility access." Mouse
  event types are listed with no such condition
  (<https://developer.apple.com/documentation/appkit/nsevent/addglobalmonitorforevents(matching:handler:)>).
- `CGEvent.h` (SDK 27.0) on taps: they "may only receive key up and down events if access for
  assistive devices is enabled". The condition applies only to key events.
- `SCStreamConfiguration.showMouseClicks` (macOS 15.0) draws clicks into the stream but doesn't
  report their coordinates.
- **Inferred, not verified:** mouse-only monitoring needs no TCC grant, sandboxed or not.
  DTS advises testing TCC behaviour on a fresh Mac or VM because cached state misleads
  (<https://developer.apple.com/forums/thread/811443>).

### Scrolling capture

- Auto-scroll: posting events uses `PostEvent` (sandbox-compatible per DTS,
  <https://developer.apple.com/forums/thread/789896>: "You can post events using `CGEvent.post(…)`.
  That uses its own privilege, one that's also compatible with App Sandox." It appears under
  Accessibility in System Settings). App Review outcome: a clipboard manager was "rejected twice
  under Guideline 2.4.5, with the reviewer stating that Accessibility features should not be used
  for non-accessibility purposes" (<https://developer.apple.com/forums/thread/820594>, unresolved
  as of Sep 2026). A FIDO bridge got the same rejection only because its API raised the
  Accessibility prompt: "remove Accessibility usage for non-accessibility purposes"
  (<https://developer.apple.com/forums/thread/820676>). Pattern: **anything that makes the
  Accessibility pane appear is a likely 2.4.5 rejection**, whatever the sandbox allows.
- Guideline 2.4.5 as published today
  (<https://developer.apple.com/app-store/review/guidelines/#2.4.5>) has no clause about event
  synthesis. The rejections cite 2.4.5 generally, presumably (i) "appropriately sandboxed".
  The ticket's "Guideline 2.4.5" label for auto-scroll is right in effect but not literally in the
  text.
- Manual scrolling: Xnip is on the MAS with a "Scrolling Capture" feature
  (<https://apps.apple.com/us/app/xnip-screenshot-annotation/id1221250572?mt=12>, macOS 13.5+).
  Whether it relies on manual scrolling is **unverified**: the handoff says so; the listing and site
  don't say.

### Export

- Security-scoped bookmarks: "Persist file access with security-scoped URL bookmarks" in
  <https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox>.
  Also `.withSecurityScope` "For use in an app that adopts App Sandbox"
  (<https://developer.apple.com/documentation/foundation/nsurl/bookmarkcreationoptions/withsecurityscope>).
- `com.apple.security.files.user-selected.read-write`
  (<https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.files.user-selected.read-write>).
- Drag-out: `NSFilePromiseProvider`
  (<https://developer.apple.com/documentation/appkit/nsfilepromiseprovider>). The receiver's
  delegate writes to the destination directory.
- Clipboard: `NSPasteboard` (<https://developer.apple.com/documentation/appkit/nspasteboard>).

### Video

- `SCStreamConfiguration.capturesAudio` (13.0) and `captureMicrophone` (15.0):
  <https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/capturesaudio>.
- Microphone entitlement:
  <https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.audio-input>
  and <https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.microphone>
  (Apple documents both keys under "Audio Input"; use the one Xcode writes for the sandbox capability).
- Camera: <https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.camera>.
  "the user must explicitly grant permission for each app to access cameras".
- Guideline 2.5.14: "Apps must request explicit user consent and provide a clear visual and/or
  audible indication when recording ... screen recordings, or other user inputs."

### Vision and Foundation Models

- `VNRecognizeTextRequest` (macOS 10.15):
  <https://developer.apple.com/documentation/vision/vnrecognizetextrequest>.
- `SystemLanguageModel` (macOS 26.0): "Model availability depends on whether the device and
  region supports Apple Intelligence"
  (<https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel>). Neither page
  lists an entitlement.

### Platform pieces

- `com.apple.security.network.client`
  (<https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.network.client>).
  Sentry: crash data goes to `NSCachesDirectory`, which "is local to the application" when sandboxed
  (<https://blog.sentry.io/macos-security-update>, 2017, old). That sentry-cocoa needs nothing
  beyond `network.client` is **inferred**.
- `SMAppService.mainApp` (macOS 13.0): "configure the main app to launch at login"
  (<https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp>).
- Guideline 2.4.5(iii) (no login launch without consent) and (vii) (updates only through the MAS).

### TestFlight for macOS

- <https://developer.apple.com/testflight/>: 100 internal testers, "up to 10,000 external testers",
  public links. External testers need "your first build already approved by App Review for
  TestFlight". It includes screenshot feedback and crash reports.
- <https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview>:
  "You can test a build for up to 90 days." TestFlight for Mac needs Xcode 13 or later.
- Sandbox: neither page says so outright. App Store Connect rejects unsandboxed uploads with
  ITMS-90296 "App sandbox not enabled" (DTS in <https://developer.apple.com/forums/thread/768361>).
  So a TestFlight build is effectively a MAS build (**inferred**).

### Known App Review rejections relevant to a screenshot or menu-bar utility

| Guideline | Trigger | Source |
|---|---|---|
| 2.4.5 | Anything that raises the Accessibility prompt (event taps with `.defaultTap`, `CGEvent.post` for auto-paste or auto-scroll, AX API) | forums 820594, 820676 |
| 2.4.5(iii) | Launch at login enabled without consent | Guidelines |
| 2.4.5(vii) | Sparkle or any other self-updater in the MAS build | Guidelines |
| 4 (Design) | Menu-bar app whose menu is reachable only by right-click: "Users should not have to right click to access menu items" | <https://developer.apple.com/forums/thread/764643> |
| 2.5.14 | Recording without a clear indicator or consent | Guidelines |
| 5.1.1(ii) | Crash or usage reporting without consent and an easy opt-out | Guidelines |
| 2.4.4 | Asking users to change system settings unrelated to core function (⌘⇧3/4/5 takeover is related, **inferred** OK) | Guidelines |

No rejection reports specific to screenshot apps were found in the forums. Snagit, Xnip, ScreenFloat
and Monosnap ship on the MAS (per the handoff); none of them was inspected with `codesign`.

## Open items needing a prototype

1. ⌘⇧3/4/5 via `RegisterEventHotKey` after the system bindings are disabled: does it fire, and
   does it fire again after re-login?
2. Confirm that a Carbon hot key is consumed (Xcode doesn't also act on ⌘⇧1).
3. Mouse-only global monitor in a sandboxed build on a clean VM: no TCC prompt?
4. Does `SCContentSharingPicker` let window capture run without the Screen Recording grant?
