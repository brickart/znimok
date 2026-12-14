---
status: partly superseded by ADR-0023 (the hotkey note only; the macOS 14 floor stands)
---

# Target macOS 14, build against the latest SDK, gate Apple Intelligence behind macOS 26

The deployment floor is **macOS 14.0**. We build against the latest SDK and gate the Apple
Intelligence features (the Foundation Models on-device LLM, planned for Layer 5) behind
`if #available(macOS 26, *)`. macOS 14 is the lowest floor that still gives us the two APIs the
app actually wants: `SCScreenshotManager.captureImage(...)` (a one-shot still capture, no
`SCStream` setup/teardown) and `@Observable` (the Observation macro for clean pure-core models).
Everything in Layers 1–4 — capture, editor, annotation, blur, export — is covered at 14, so
going higher buys nothing for the MVP while shrinking the install base.

Apple Intelligence is the only thing that truly needs a newer OS: Foundation Models requires
macOS 26 (and Apple Silicon). Gating it with `if #available` is exactly the mechanism Apple
built for "new APIs on an old floor," so the MVP installs broadly today and the AI features
light up for users on 26+ without forking the codebase.

Related permission note: Layer 1's hotkey uses a **CGEventTap** (Quartz Event Services) rather
than Carbon `RegisterEventHotKey`, to stay pure-Swift and dependency-free. It first shipped as an
`NSEvent` global monitor, but that API is observe-only — it cannot consume the key, so Cmd+Shift+1
leaked through to whatever app was frontmost (e.g. Xcode also acted on it). A `.defaultTap`
CGEventTap consumes the matched key so only Znimok reacts. Session-wide key capture still requires
the **Accessibility** permission, so the MVP asks for two TCC permissions (Screen Recording for
capture + Accessibility for the hotkey) instead of one. Accepted because the mechanism is isolated
behind the `Shortcuts/Live` seam (ADR 0004) — indeed the NSEvent→CGEventTap swap touched only that
seam — so it does not warrant its own ADR.

Considered and rejected: a **hard macOS 26 minimum** — dead-simple (no availability gating) but
amputates almost the entire MVP audience for a framework only Layer 5 calls. A **macOS 13 floor**
— loses `SCScreenshotManager` one-shot capture and `@Observable`. A **macOS 15 floor** — smaller
audience than 14 with no feature gain for Layers 1–4.
