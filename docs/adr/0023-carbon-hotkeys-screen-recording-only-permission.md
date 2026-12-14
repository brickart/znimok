# Carbon hotkeys; Screen Recording is the only permission

Supersedes the hotkey note in ADR 0005. The rest of 0005 (the macOS 14 floor, Apple Intelligence
gated to macOS 26) still stands.

The Screenshot Shortcuts are registered with Carbon `RegisterEventHotKey` instead of a `.defaultTap`
CGEventTap. Znimok asks for **one** permission, Screen Recording. The Accessibility permission goes.

Why: ADR 0005 chose the CGEventTap because an `NSEvent` global monitor can't consume the key, and it
accepted Accessibility as the price. The Mac App Store build (ADR 0021) is sandboxed, and a second
permission prompt is a real cost in the first run. "Prototype · Sandboxed hotkey and input spike"
(#115) showed that Carbon hotkeys register, fire and **consume** the key in a sandboxed build with
`AXIsProcessTrusted` false: ⌘⇧N with Finder frontmost made no new folder. So the leak 0005 was
working around doesn't happen, and Carbon needs no permission at all. The mechanism stays behind the
`Shortcuts/Live` seam (ADR 0004).

Carbon is deprecated in name but `RegisterEventHotKey` is still how sandboxed apps register global
hotkeys, sindresorhus/KeyboardShortcuts included. A wrapper library is optional, and it would use
the same call underneath.

## Considered and rejected

- **Keep the CGEventTap in the sandbox:** it works with Accessibility, but it's a second prompt for no
  gain, and a sandboxed app asking for Accessibility draws App Review scrutiny.
- **SCContentSharingPicker** to skip the Screen Recording prompt: on macOS 27 it still prompts, and it
  adds a pick step to every capture (#115). The standard ScreenCaptureKit path stays.

## Consequences

- ⌘⇧3/4/5 register `OK` even while the system Screenshots shortcuts are on, and the system still
  wins. The registration result can't detect the conflict, so ADR 0018's onboarding requirement
  stands.
