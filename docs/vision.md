# Vision: Znymok

Rewritten 2026-11-19 for the Mac App Store launch. Built on "North star and positioning for the MAS
launch" (#110). Sequencing is in `roadmap.md`, parked ideas in `feature-ideas.md`.

## The promise

> **Screenshots that explain themselves. Sketch it, hide the secrets, paste.**
>
> Nothing leaves your Mac.

Znymok is a small native macOS menu bar utility for **Share Preparation**: capturing part of the
screen, explaining what matters, hiding what's private, and pasting the result into a chat, ticket,
doc or AI tool. It should feel like a system utility, not an image editor, a design tool or an AI
chat app.

## The niche

The bold, simple annotation app the incumbents are leaving behind: Skitch is abandoned, Monosnap is
collapsing, and Snagit's Mac App Store build loses support at the end of 2026. Their users want to
point at something, write a few words and send it, quickly.

Znymok goes **deep, not broad**. It does Share Preparation better than anyone instead of covering
every capture type. Video recording, scrolling capture, cloud sharing and a screenshot library are
deliberately not part of it (`feature-ideas.md`).

## The identity

Annotations are **hand-drawn**: rough strokes and Playpen Sans text (ADR 0013). A screenshot that
looks sketched by a person reads as an explanation, not a document. This is both what people
*notice* and what we *say*. The editor chrome stays native; the personality lives in the output the
audience sees. **Clean Style** turns it off for customer-facing work.

## Privacy

Screenshots of real work contain API keys, tokens, emails, account IDs, customer data and internal
dashboards. Znymok helps hide them before anything is shared:

- **Manual Redaction**: drag over anything to pixelate or blur it.
- **Secret Detection**: on-device recognition that proposes redactions over keys, tokens, emails and
  similar, which the user keeps or removes. Free, because it's in the promise.
- **Custom Secret Rules** (Pro): a company's own token formats on top of the built-in rules.

AI in Znymok serves privacy. It isn't the headline. Nothing is uploaded, ever.

## Who it's for

The **Technical Specialist**: engineers, QA, support, founders and product operators who share
screenshots of technical work every day, often of logged-in dashboards, terminals, admin panels and
tickets. Broader users are welcome but not designed for.

## The workflow

```text
Hotkey
→ native-feeling capture (area, window, full screen, repeat)
→ Temporary Editor
→ sketch: arrows, shapes, numbers, freehand, text
→ hide: Manual Redaction, Secret Detection
→ crop
→ copy, drag out, or save
```

Or skip the editor: instant copy, or OCR straight to the clipboard.

## How it's sold

Free on the Mac App Store, complete for capturing, annotating, redacting and exporting. **Pro** is one
one-time purchase for screenshots going somewhere that matters: OCR, Clean Style, Custom Secret Rules,
and Backdrop once it ships. Never a subscription, and a feature never moves from free into Pro
(ADR 0021, ADR 0022).

## Public copy

Don't name other apps in the listing, on the site or in public positioning ("Excalidraw for
screenshots", "Shottr-like"). App Review Guideline 2.3.7 forbids it. Both stay internal shorthand.

## Goal

Public Mac App Store launch with a late-January 2027 submission, then a steady $3–5K a month by the
end of year one. A side project, carried through to the end.
