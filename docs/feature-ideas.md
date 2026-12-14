# Feature ideas

Ideas we've discussed but won't build before the Mac App Store launch. They live here for future
discussion. Nothing here is committed: `docs/roadmap.md` lists only the committed route.

Each entry gives the idea, why it's parked, and what would bring it back.

## Video recording (former Layer 8, V1–V5)

Region/window recording to MP4, microphone and system audio, a trim editor, GIF export, webcam overlay.

- **Why parked:** Znimok's niche is going deep in Share Preparation, not broad across capture types.
  Video is the most crowded part of the market (CleanShot Studio Mode, Screen Studio, Cap), and it's
  the one area where the Hand-Drawn Style gives no edge. Cut from the north star on 2026-11-18
  ("North star and positioning for the MAS launch", #110).
- **Brings it back:** a new effort with its own positioning, not a resumption of Layer 8: a
  recording studio for product demos, with its own wayfinder map after launch. That effort decides
  whether it's a second app, a large separate purchase inside Znimok, or both sold together. Free
  clips up to 15 seconds with longer recording paid is one Pro candidate (#112).

## Scrolling capture (former Layer 9)

Capturing content taller than the screen. In the sandbox this means user-scrolled stitching only:
auto-scroll needs the Accessibility permission, which App Review rejects (Guideline 2.4.5).

- **Why parked:** the biggest remaining build and the least tied to the identity. Ruled out of the
  launch and out of the first update (#110).
- **Brings it back:** repeated requests from paying users. If it comes back, vertical stitching is a
  **Pro** candidate (#112).

## Describe-for-LLM

Turning a screenshot into concise, LLM-ready text context, locally.

- **Why parked:** AI is no longer the headline. It serves privacy (Secret Detection), and its value
  depends on local model quality (#110).
- **Brings it back:** users asking for it after launch.

## Cloud sharing

Upload-and-link sharing.

- **Why parked:** contradicts "Nothing leaves your Mac", and it's breadth, not depth (#110).
- **Brings it back:** a deliberate change to the privacy promise.

## Freehand eraser and highlighter

- **Why parked:** select and delete covers whole strokes. A translucent rectangle fill covers
  highlighting. Partial-stroke erasing is a whole interaction model.
- **Brings it back:** evidence that whole-stroke delete isn't enough.

## Screenshot history / library

- **Why parked:** contradicts the one-capture Temporary Editor model.
- **Brings it back:** a redesign of the Temporary Editor model.

## Timed capture and a true multi-display overlay

- **Why parked:** not part of the core Share Preparation flow.
- **Brings it back:** user requests.

## Filename templates, JPEG export, 1x/2x toggle

- **Why parked:** export is already correct at retina (ADR 0007). Templates and formats are the first
  steps toward a settings dashboard (ADR 0017).
- **Brings it back:** a new ADR amending ADR 0017.

## Collage

Several screenshots on one canvas: before/after, or a few numbered steps, exported as one image.

- **Why parked:** the Temporary Editor holds one capture. A collage needs an editor that holds
  several, which is new screens and a new way of working, too large for the January date.
- **Brings it back:** a Pro update after launch ("Pro bundle and pricing", #112). It's a strong
  reason for support and QA users to stay on Pro.

## Style packs (Sketchbook Shelf)

Small paid add-ons next to Pro: fonts, roughness styles, palettes, QA/Support/Dev sticker sets,
Backdrop gradient packs. Optionally a yearly pass that keeps every pack released that year.

- **Why parked:** a content treadmill for a solo developer, and it can feel nickel-and-dime. Pro
  comes first (ADR 0022). Modelled in `docs/research/pro-pricing-scenarios.md`.
- **Brings it back:** Pro sales are steady and existing payers want more looks.

## Team seats (Free Hands, Paid Policy)

Free for individuals; companies pay per seat (Mac App Store multiseat business purchasing) for
local policy: company Secret Detection rules, a locked brand style, blocking export until secrets
are hidden. Delivered by MDM managed preferences, so nothing leaves the Mac.

- **Why parked:** selling to companies takes a solo developer's time, and Apple's team purchasing
  only launched in October 2026. Year-one revenue was estimated at only $1–2.2K a month.
- **Brings it back:** a year-two experiment, once there's a free user base and the purchasing flow
  has a track record.

## Yearly paid editions (rejected)

A free app plus a paid "Studio 20XX" app each year, with bundle upgrades for previous owners.

- **Why rejected:** App Review 4.3 can reject a free/paid pair of the same app, and a weak year
  reads as a subscription in disguise. Recorded so it isn't proposed again without new facts.
