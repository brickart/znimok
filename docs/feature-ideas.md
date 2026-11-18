# Feature ideas

Ideas we've discussed but won't build before the Mac App Store launch. They live here for future
discussion. Nothing here is committed: `docs/roadmap.md` lists only the committed route.

Each entry gives the idea, why it's parked, and what would bring it back.

## Video recording (former Layer 8, V1–V5)

Region/window recording to MP4, microphone and system audio, a trim editor, GIF export, webcam overlay.

- **Why parked:** Znymok's niche is going deep in Share Preparation, not broad across capture types.
  Video is the most crowded part of the market (CleanShot Studio Mode, Screen Studio, Cap), and it's
  the one area where the Hand-Drawn Style gives no edge. Cut from the north star on 2026-11-18
  ("North star and positioning for the MAS launch", #110).
- **Brings it back:** a new effort with its own positioning, not a resumption of Layer 8.

## Scrolling capture (former Layer 9)

Capturing content taller than the screen. In the sandbox this means user-scrolled stitching only:
auto-scroll needs the Accessibility permission, which App Review rejects (Guideline 2.4.5).

- **Why parked:** the biggest remaining build and the least tied to the identity. Ruled out of the
  launch and out of the first update (#110).
- **Brings it back:** repeated requests from paying users.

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

## License / feature-flag layer

- **Why parked:** it waits for "Pro bundle and pricing" (#112). The entitlement shape depends on the
  purchase model. On the MAS it becomes StoreKit IAP, not licence keys.
- **Brings it back:** resolving #112. This moves it onto the roadmap, not just out of this file.
