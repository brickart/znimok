# Competitor features: the cells that matter for MAS positioning

Research for [#108](https://github.com/brickart/znymok/issues/108), under the Mac App Store strategy map [#106](https://github.com/brickart/znymok/issues/106). Collected on **2026-11-18**.

This updates the 13-app matrix referenced in `docs/handoffs/handoff-macos-screenshot-app-en.md`. The earlier artifact could not be fetched, so the relevant cells are rebuilt here from primary sources.

## Sources and method

- **MAS listings.** Data comes from Apple's own endpoints: the iTunes Search/Lookup API (`itunes.apple.com/search`, `/lookup`), the `apps.apple.com/{us,gb,de}/app/id…?platform=mac` product pages (price, in-app purchase list, full version history), and the customer-reviews RSS feed (`itunes.apple.com/us/rss/customerreviews/…/json`).
- **Feature claims.** These come from official product sites, changelogs, and the MAS description or release notes, which the developer writes.
- **Ratings caveat.** For Mac-only apps, Apple's public endpoints return no aggregate star rating. The Lookup API returns `userRatingCount: 0`, and the web product page says "hasn't received enough ratings", even for apps with hundreds of reviews. The **aggregate MAS star rating and rating count are therefore unverified** for every Mac-only app below. Instead, this report gives **US written reviews** from Apple's RSS feed: the count, the mean of their stars, and the date range. The feed caps at the 500 most recent reviews.
- **Prices** are US storefront prices unless noted. Where GB or DE prices differ, they are given.
- Anything not confirmed from a first-party source is marked **(unverified)**.

## 1. The "?" cells, resolved

| Cell | Answer | Source |
|---|---|---|
| OCR in Monosnap | **Yes.** Added in v6.1.0 (2023-08-09) as "BETA: Recognize & copy text with 'Capture area' tool. Use CMD+R". v6.2.0 (2025-03-08) adds "Enhanced OCR… scans each uploaded screenshot and stores metadata". The current description doesn't advertise it. | MAS version history, [apps.apple.com/us/app/id540348655](https://apps.apple.com/us/app/id540348655) |
| OCR in Zight | **Yes, in the Mac app only.** The guide says it is "only available on Mac", with Windows and Chrome not yet supported. Whether OCR runs locally or in the cloud is not stated (unverified). | [zight.com guide](https://zight.com/guides/extract-ocr-from-screenshots-using-zight-mac-app), [support article](https://support.zight.com/hc/en-us/articles/33356050100375) |
| Scrolling capture in ScreenFloat | **No.** It isn't mentioned on the official site, in the MAS description, or anywhere in the MAS version history. The only "scroll" feature is scrolling over a floating shot to change its opacity. | [eternalstorms.at/screenfloat](https://www.eternalstorms.at/screenfloat/), MAS listing [id414528154](https://apps.apple.com/us/app/id414528154) |
| Scrolling capture in Xnapper | **No.** It isn't on the product site, the pricing page, or any changelog entry through v1.18.1 (2026-08-28). | [xnapper.com](https://xnapper.com/), [xnapper.com/changelog](https://xnapper.com/changelog) |
| Zight on the MAS? | **Yes.** "Zight Screen Recorder", id417602904, is free with no IAP. v8.7.3 was released 2026-08-05. The listing dates from the CloudApp era (first released 2011). | [apps.apple.com/us/app/id417602904](https://apps.apple.com/us/app/id417602904) |
| Lightshot on the MAS? | **Yes, but stale.** "Lightshot Screenshot", id526298438, is free. v2.22 was last updated **2019-07-26** and is 0.7 MB. The official site's "Download for Mac" button links to this listing. There are 0 US written reviews in the feed. | [apps.apple.com/us/app/id526298438](https://apps.apple.com/us/app/id526298438), [app.prntscr.com](https://app.prntscr.com/en/index.html) |

The handoff's MAS presence claims were re-checked with the Search API. **CleanShot X, Shottr and Xnapper (Mac) have no MAS listing.** Xnapper has an *iOS* App Store app (id1630178233, 4.19 from 21 ratings), not a Mac one. **ScreenFloat, Monosnap, Capto, Xnip, TextSniper and Snagit 2024 are on the MAS.**

## 2. MAS-focused feature matrix

Legend: ✓ = shipped (per first-party source), — = not offered or not mentioned by any first-party source, ~ = partial. "Auto-redact" means automatic detection of sensitive data, not just a manual blur tool. "Reviews" are US written reviews from RSS (count, mean stars).

### Established apps

| App | On MAS? | MAS price / model | Scrolling | OCR | Pin/float | Auto-redact | AI | Hand-drawn style | Video | Reviews (US RSS) |
|---|---|---|---|---|---|---|---|---|---|---|
| **CleanShot X** | No (direct + Setapp) | n/a. Direct: $35 one-time with 1 yr of updates, $19/yr renewal. Pro is $10/user/mo, billed annually. | ✓ | ✓ on-device | ✓ | — not on site | — | — | ✓ | n/a |
| **Shottr** | No (direct) | n/a. Direct: free, Basic $12, Friends Club $30 (one-time, up to 5 Macs). | ✓ | ✓ | ✓ | ~ "text-only" pixelate mode | — | **✓ since v1.9 (2025-11-23)** | — | n/a |
| **Xnapper** | No (direct + Setapp; iOS app on the App Store) | n/a. Direct: $29.99 / $54.99 / $79.99 perpetual with 1 yr of updates. | — | ✓ on-device (Vision) | — | ✓ emails, cards, IPs, API keys (on-device not stated) | — | — | — | n/a |
| **ScreenFloat** | Yes (+ direct + Setapp) | **$17.99 paid upfront** (DE €19.99). Optional tip IAPs from $0.99 to $8.99. | — | ✓ | ✓ (core) | ~ "quicksmart-redact" of detected text, data and faces | — | — | ✓ | **201, 4.80** (2011–2026) |
| **Monosnap** | Yes (+ direct, unverified) | **Free + subscription IAP.** Non-commercial: $4.49/mo, $44.99/yr, $99.99 lifetime. Commercial: $14.49/mo, $85.99/yr. | — (unverified) | ✓ beta since 2023 | — | — | — | — | ✓ | **50, 2.58** |
| **Capto** | Yes (+ direct + Setapp) | **Free + lifetime IAP** at $29.99 / $49.99, with a 15-day trial | ~ web pages only | — | — | — | — | — | ✓ | **106, 3.40** |
| **Xnip** | Yes (MAS only; site links to the MAS) | **Free with watermark.** Pro is $4.99/yr, or a one-time "No watermark & Edit window" unlock at $7.99 / $9.99. | ✓ | ✓ on-device (per site) | ✓ | — | — | — | — | **82, 3.87** |
| **TextSniper** | Yes (+ direct via Gumroad) | **$9.99 paid upfront** | n/a | ✓ (only feature) | — | — | — | — | — | **180, 4.59** |
| **Snagit** | Yes, as **"Snagit 2024"** | **$49.99 perpetual** (DE €59.99). Support and updates for this version end **2026-12-31**. | ✓ incl. automatic | ✓ (unverified in MAS listing) | — | ~ "Experimental" auto-blur of PII and faces (2024.2.4) | — | — | ✓ | **4, 2.25** |
| **Zight** | Yes (+ direct) | **Free, no IAP.** The paid SaaS is bought outside the app: Create $9.95, Collaborate $12 per user/mo, billed annually. | ✓ since 8.3.0 (2024-09) | ✓ Mac only | — | — | ✓ cloud transcripts, summaries, titles (paid) | — | ✓ | **250, 3.86** |
| **Lightshot** | Yes (stale, 2019) | Free | — | — | — | — | — | — | — | 0 |
| **Skitch** | Yes (stale, 2020) | Free. IAPs are Evernote Premium. | — | — | — | — | — | — | — | **500+, 3.63** |
| **iShot / iShot Pro** | Yes | iShot: **free + subscription** at $0.99/mo or $4.49/yr. iShot Pro: **$12.99 upfront**. | ✓ claims **automatic** scrolling | ✓ + translation | ✓ | — | — | — | ✓ | **129, 4.61** / **23, 4.39** |

### Newer MAS entrants relevant to Znymok (found via MAS searches)

| App (MAS id) | First MAS release | MAS price / model | Notable for Znymok | Reviews (US RSS) |
|---|---|---|---|---|
| **Sleekshot** (6745431351) | 2026-02-23 | **Free, no IAP** | **Hand-drawn arrows**, plus **"sketch"** rectangles and ellipses among 7 styles per tool. Also freeze-screen capture, a ⇧⌘4 takeover, and free recording. | 0 |
| **Annotide** (6813262458) | 2026-09-24 | Free + **$9.99 one-time unlock**, 14-day trial | **Apple Intelligence on-device** descriptive capture names and text summaries (macOS 26). Local OCR and search. Scrolling capture in Safari and Chrome only. | 0 |
| **HootShot** (6764158476) | 2026-05-05 | Free + **$19.99 Pro** | **On-device auto-redact** ("Apple's Vision framework plus local pattern matching") of emails, API keys, tokens, cards and faces | 0 |
| **Shotter** (6761694366) | 2026-04-24 | Subscription: $2.99/wk, $5.99/mo, $69.99/yr | Claims scrolling capture "automatically" and PII auto-redact (Pro) | 0 |
| **Tidyshot** (6758950886) | 2026 | Free + $9.99 unlock | One-click auto-hide of emails, phones, cards and addresses. OCR. | 2, 5.0 |
| **Screen Snipe** (6759236400) | 2026-03-20 | Free, open source | On macOS 26, Apple Intelligence tidies OCR text on-device | 0 |
| **Deskeen** (6746357941) | 2025-09-01 | **$5.99 upfront** | OCR, pins, "Apple Intelligence support (macOS 15.3+)" | 10, 4.0 |
| **Shareshot** (6474271573) | 2024 | Free + $1.99/mo, $14.99/yr | Frames. "Automatic detection of Identification, Financial information and Faces". Universal app, so the web page shows **5.0 (33 ratings)** in the US. | 20, 4.2 |
| **Apowersoft Screenshot** (955324462) | 2015 | Free + $12.99/mo, $39.99/yr (personal) | "Smart redaction… automatically detect faces and potentially sensitive text" | 35, 3.03 |

Direct-only apps worth knowing: **ShotShot** ([shotshot.app](https://shotshot.app/)) is free and offers a **"Hand-drawn" arrow style** and on-device auto-redaction. **Shotbolt** ([shotbolt.app](https://shotbolt.app/)) costs $9.99, rising to $19.99 after 2026-12-31, requires macOS 26, and offers on-device Redact and an Apple Intelligence switch. It also has an App Store listing, "Shotbolt Lite" (id6828377176), which appears to be iPhone-first (unverified for Mac).

## 3. Dual-channel apps: what the MAS build lacks

| App | Channels | MAS vs direct difference | Source |
|---|---|---|---|
| **ScreenFloat** | MAS, direct (Paddle), Setapp | **None.** "There is no difference in functionality between the different versions (Mac App Store, Trial, Setapp)." Price is the same: €19.99 / $17.99 / £17.99. | [eternalstorms.at/screenfloat](https://www.eternalstorms.at/screenfloat/) |
| **Snagit** | MAS (2024 perpetual), direct (subscription, "current version 2026") | The MAS build is **frozen at Snagit 2024**: "TechSmith will provide technical support and updates for this specific version through December 31, 2026." Snagit 2025/2026 features, are only in the direct subscription; that this includes Smart Redact as a non-experimental feature is unverified. TechSmith no longer sells perpetual licences directly. Direct USD price is ~$39/yr per third-party listings (unverified; TechSmith's store geo-served IDR 299,000/yr). | MAS listing [id6451154048](https://apps.apple.com/us/app/id6451154048), [TechSmith support](https://support.techsmith.com/hc/en-us/articles/203732728), [TechSmith store](https://www.techsmith.com/store/snagit) |
| **Zight** | MAS, direct | MAS 8.2.0 notes: "removed the automatic enabling of 'do not disturb' when recording in our Mac App Store version." No other documented gaps. Billing happens off-store. | MAS version history [id417602904](https://apps.apple.com/us/app/id417602904) |
| **TextSniper** | MAS, direct (Gumroad) | Pricing differs: Gumroad charges $7.99 for 1 Mac or $9.99 for 3 Macs, and the site labels the MAS option "Unlimited License – $11.99" while the MAS currently shows $9.99. No feature gap is documented. | [textsniper.app](https://textsniper.app/) |
| **Capto** | MAS, direct, Setapp | MAS lifetime IAP is $29.99 / $49.99. Direct is ~$29.99 for 2 Macs (third-party listing, unverified). One reviewer reports paying extra for the MAS version. No feature gap is documented. | MAS listing, [globaldelight.com/capto](https://www.globaldelight.com/capto/) |
| **Monosnap** | MAS, direct (unverified) | Not documented (unverified) | — |
| **CleanShot X / Xnapper** | Direct + Setapp | No MAS build. Xnapper's iOS app is a separate purchase. | [cleanshot.com/pricing](https://cleanshot.com/pricing), [xnapper.com/pricing](https://xnapper.com/pricing) |

**This contradicts the handoff.** The handoff cites ScreenFloat as the model for "Option B" (a sandboxed MAS core, with Accessibility-only features in the direct build). The developer states the opposite: the builds are at **full parity**. No competitor found documents a feature-reduced MAS build. The only MAS-specific gaps on record are Zight's auto-DND and Snagit's frozen version.

**Scrolling capture ships in MAS builds.** Xnip and Zight have it. **Snagit 2024 MAS** release notes mention "Automatic Scrolling capture", and **iShot** and **Shotter** both claim automatic scrolling in their MAS descriptions. This weakens the premise in ADR 0009 that scrolling capture "is not fixable at all" under the sandbox. How these apps scroll other apps from inside the sandbox (synthetic events with an Accessibility grant, or user-driven scrolling with auto-stitch) is **unverified**. It is worth a targeted spike before the replacement ADR for 0009.

## 4. MAS monetisation patterns (current prices, US)

| Model | Examples |
|---|---|
| Paid upfront | ScreenFloat $17.99, TextSniper $9.99, iShot Pro $12.99, Deskeen $5.99, Snagit 2024 $49.99, SnapNDrag Pro $9.99, FinalShot $2.99 |
| Free + one-time unlock (often with trial IAP) | Annotide $9.99, Tidyshot $9.99, HootShot $19.99, FletchShot $9.99, Xnip $7.99/$9.99, Capto $29.99/$49.99 |
| Free + subscription | Monosnap ($4.49/mo to $85.99/yr), iShot ($4.49/yr), Xnip Pro ($4.99/yr), Shotter ($69.99/yr), Apowersoft ($39.99/yr), Shareshot ($14.99/yr) |
| Free client for a cloud SaaS | Zight (billed outside the store), Jumpshare (MAS IAP $9.99/mo, $99.99/yr) |
| Tips only | ScreenFloat (on top of the upfront price) |

The best-reviewed apps are paid upfront with no subscription: ScreenFloat (4.80) and TextSniper (4.59). One ScreenFloat reviewer writes: "first: no subscription! no data collected! you love to see it!!!" (2026-07). Reviews punish apps that move from free to paid: Xnip ("It used to be free", "when you try to annotate an image, it asks for money") and iShot (an upgrade that "ask you to purchase for the same functionality").

## 5. Reviews: recurring praise and complaints

All of the following are drawn from US written reviews in the RSS feed.

- **ScreenFloat (4.80, 201 reviews).** Praise: daily use for years, floating shots, the Shots Browser library, a responsive developer, no subscription. Complaints, mostly old: the v2.0 migration broke the menu bar, and settings are hard to find when the menu-bar icon is hidden. A 2018 review asked for text annotation.
- **TextSniper (4.59, 180 reviews).** Praise: "copy the uncopyable", daily use, support. Complaints: OCR accuracy regressions, the app breaking on macOS 27 ("Golden Gate") until patched, and missing languages.
- **Monosnap (2.58, 50 reviews).** It is collapsing. Since v6.35 (Oct–Nov 2025): "Copy to clipboard broken", freezes, "7.0 leaks memory until the Mac freezes", and "almost abandon-ware". Its long-time praise was for simple annotation and blur, free use, and SFTP upload.
- **Capto (3.40, 106 reviews).** Complaints: glitches that require reboots, paywalled system audio, licence or registration trouble, and scrolling capture limited to web pages. Praise: capture is "5 stars", but the UI is "bulky".
- **Xnip (3.87, 82 reviews).** Praise: simple and the "easiest to use", and "*Almost* replaces all Skitch features". Complaints: paywalled annotation, hotkeys breaking on Sequoia, scrolling not working for some users, and the upsell menu item placed first.
- **Zight (3.86, 250 reviews).** Praise: an instant share link. Complaints: failed uploads, re-login prompts, crashes during recording, and "SPAM" marketing.
- **Skitch (3.63, 500+ reviews).** Recent reviews are overwhelmingly about abandonment: "No update in 6 years and INTEL only", "Not Working For Mac OS Tahoe", but also "Old but still best… exactly right balance of simplicity/complexity". There is a **displaced Skitch audience** that wants fast, bold, simple annotation.
- **Snagit 2024 MAS (2.25, 4 reviews).** There is barely any MAS traction. Complaints are a delayed capture tool and glitches.
- **iShot (4.61, 129 reviews).** It is mostly praised by Chinese-language users for its feature breadth. Complaints are about broken scrolling output.

## 6. Hand-drawn annotations and local AI

**Hand-drawn or sketch style exists, but only as a per-tool option.**

- **Shottr** (direct) added a "Hand-drawn style option for Text, Arrow, Oval and Rectangle objects" in v1.9 (2025-11-23). See [shottr.cc](https://shottr.cc/).
- **Sleekshot** (MAS, free) offers "7 arrow styles, from clean and simple to hand-drawn…" and "Rectangles and ellipses in 7 styles: solid, sketch, neon…". It is the **only MAS app found with a sketch style**.
- **ShotShot** (direct, free) lists a "Hand-drawn" arrow style.

None of these makes hand-drawn the product's identity: a consistent rough rendering across every tool, a handwriting font, and a single global toggle, as in ADRs 0013–0015. None mentions Excalidraw. The search for "excalidraw" returned only whiteboard and notes apps.

**Local auto-redaction is now common on the MAS.** It is no longer an open niche. Apps include HootShot, Shotter, Tidyshot, Shareshot, Apowersoft, Conjuly and SnipTool, plus single-purpose redactors such as ShadowClip, Yivra, Kage and SnapRedact. Most use Vision OCR and pattern matching. Among established apps, Xnapper has it (direct), Snagit has it (experimental in MAS 2024, Smart Redact in direct), and ScreenFloat has semi-automatic "quicksmart-redact" of detected data and faces.

**Local AI "describe" or naming is emerging, but only in small or new apps.**

- Annotide: Apple Intelligence capture names and summaries.
- Screen Snipe: Apple Intelligence text cleanup.
- CloudShots, SnapRecall and NamingAI: on-device names, descriptions and tags. These are organisers rather than capture tools.
- Deskeen: "Apple Intelligence support".

None of the established apps (CleanShot X, ScreenFloat, Shottr, Xnapper, Monosnap, Xnip) advertises an AI feature. Zight's AI is cloud-based and aimed at video.

## 7. Implications for MAS positioning (input to #110)

1. **The premium MAS all-in-one slot is thin.** ScreenFloat is the only well-reviewed, actively maintained premium app. Its focus is floating and library, with no scrolling capture. Snagit's MAS build reaches end of support on 2026-12-31. Monosnap's MAS reputation is in free fall. Lightshot (2019) and Skitch (2020) are abandoned.
2. **The displaced Skitch and Monosnap users are a concrete audience** for "fast, bold, simple annotation". This fits the Hand-Drawn Style identity.
3. **Hand-drawn as identity is still unclaimed.** It exists only as a minor style option (Sleekshot on the MAS, Shottr and ShotShot direct). Sleekshot is free and shows the idea isn't protected, so Znymok must win on coherence and quality rather than on the feature's existence.
4. **On-device auto-redaction is table stakes for new entrants**, not a differentiator. Apple Intelligence "describe" is open among serious capture apps, but cheap to copy.
5. **Paid upfront, or a one-time unlock in the $9.99–$19.99 range**, matches the best-reviewed apps. Subscriptions for a screenshot tool draw complaints.
6. **Revisit the sandbox and scrolling premise.** Four MAS builds ship or claim scrolling capture, two of them automatic. Verify the mechanism before closing ADR 0009's replacement.

## Unverified items

- Aggregate MAS star ratings and rating counts for all Mac-only apps (Apple's public endpoints don't expose them).
- Whether Zight's OCR runs locally.
- Whether Xnapper's redaction runs on-device.
- Monosnap's direct-channel build and any differences from the MAS build.
- Direct prices for Capto and Snagit (from third-party listings).
- OCR in the Snagit 2024 MAS build.
- How MAS apps implement automatic scrolling capture under the sandbox.
- Whether Shotbolt Lite runs on the Mac.
