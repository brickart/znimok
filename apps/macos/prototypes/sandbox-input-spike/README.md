# PROTOTYPE · Sandbox Input Spike (#115)

Throwaway. Lives on branch `prototype/sandbox-input-spike` only and is never merged.

It's a sandboxed app (App Sandbox entitlement only, Hardened Runtime, Apple Development signature) that registers Carbon hotkeys and tries two screen-capture paths. Everything it does is written to the window log.

## Build

```sh
./build.sh   # → SandboxInputSpike.app + SandboxInputSpike.zip (universal, macOS 14+)
```

## Run on a clean VM (macOS 15 and macOS 26)

Use a fresh user with no TCC grants. Copy the zip over, unzip it, then run
`xattr -dr com.apple.quarantine SandboxInputSpike.app` and open the app (right-click → Open if Gatekeeper complains).
The first log line must say `sandboxed: YES`, and `AXIsProcessTrusted → false`.

### Q1: Carbon hotkeys fire and are consumed
1. Click into **Finder** so it's frontmost. Press ⌘⇧1, ⌘⇧2, ⌘⇧R. Each one should log `🔥 FIRED … frontmost app: Finder`.
2. **Consumption:** with Finder frontmost, press ⌘⇧N. If the log fires and Finder makes **no** new folder, the key was consumed.
3. Control: click **Unregister all**, press ⌘⇧N in Finder again. A folder should appear now. Then click **Re-register hotkeys**.
4. Did any Accessibility or Input Monitoring prompt appear? (Expected: none.)

### Q2: ⌘⇧3/4/5 after disabling the system bindings
1. With the system bindings **on**, press ⌘⇧3/4/5. Expected: the system screenshot tool reacts and the app logs nothing.
   Note that registration already returns OK even while the bindings are on, so only firing tells us anything.
2. System Settings → Keyboard → Keyboard Shortcuts → Screenshots: untick all five.
3. Press ⌘⇧3/4/5 again. Do they log `🔥 FIRED`? Does this work **without relaunching** the app, or only after **Re-register**, or only after a relaunch?

### Q4: SCContentSharingPicker without the Screen Recording prompt
Do this **before** anything else touches screen capture, so TCC is still clean.
1. Click **Capture: Picker**. Pick a window. Watch: does a "would like to record this screen" prompt appear? The log should show `✅ picker capture … non-black pixel sample: YES`.
2. Do it again. Does the system ask again every time, or remember? Is there a purple or menu-bar recording indicator?
3. Control: click **Capture: TCC path**. Expected: the Screen Recording prompt appears (or the capture fails or comes back black).

Click **Copy log** and paste the log into the ticket, along with yes/no answers to the "Watch" questions (prompts are not visible in the log).
