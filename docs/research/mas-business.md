# Mac App Store business mechanics for a utility app

Research for issue #109 (parent map #106). Researched 2026-11-18.

**How to read this.** Each section separates **Facts**, which come from Apple's own pages, from
**Evidence / anecdotes**, which come from third parties. Claims marked **(unverified)** could not be
confirmed from a primary source. Apple changes its terms often. Three of them changed in 2026: EU
fees, US link-out fees, and the review guidelines. Re-check the linked pages before you commit to a
price.

---

## TL;DR for the pricing and distribution decision

1. **Commission is 15%** on paid apps and IAP while Znymok is in the Small Business Program (SBP)
   (proceeds under $1M a year). Subscriptions are 15% from the first billing cycle under SBP. Outside
   SBP they are 30% in year one and 15% after one year of paid service. In the EU, the rate on
   SBP-plus-IAP is still 15%.
2. **Every purchase model is allowed.** That covers free plus a non-consumable "Pro" unlock, a
   subscription, a lifetime non-consumable sold alongside a subscription, and paid upfront. A free
   trial is native only for auto-renewable subscriptions. One-time unlocks need the "$0 non-consumable
   `XX-day Trial`" pattern (guideline 3.1.1).
3. **Apple has no paid-upgrade mechanism.** To charge again for a major version you can sell a new
   app plus a bundle, add a new IAP, or use `AppTransaction.originalAppVersion` for grandfathering.
4. **Search ranking** uses the title (30), the subtitle (30), keywords (100 bytes), the primary
   category, and user behaviour. Apple publishes no search volumes. Apple Ads looks iPhone/iPad-only,
   so there is probably **no paid search on the Mac App Store (MAS)** (unverified).
5. **Productivity is where the screenshot competition lives.** Of the top 14 US MAS results for
   "screenshot", 10 are in Productivity and 2 in Utilities.
6. **Review** takes under 24 h for 50% of submissions and under 48 h for 90% (Apple). Rejection risks
   specific to a screenshot app are purpose strings, entitlement justification, 2.5.14 recording
   indicators, 2.4.5(iii) login items, and 2.4.5(vii) no Sparkle.
7. **A MAS build and a direct build can coexist.** Many apps do it, including ScreenFloat, Moom and
   MacWhisper. The MAS build must unlock Pro through IAP and must not require licence keys. You may
   email customers about direct purchase, and on the **US storefront** you may also link out from
   inside the app (no commission today, but a fee is pending in court). Moving buyers across channels
   is up to you: the usual tool is a crossgrade that reads the MAS receipt.
8. **"Znymok" looks free.** No app with that name exists on the Mac App Store or the iOS App Store in
   the US, GB, UA, DE or PL storefronts. Apple confirms availability only when you create the App
   Store Connect record.

---

## 1. Commission

### Facts

- **SBP rate: 15%** "on paid apps and Apple In-App Purchases". You qualify with up to $1M in proceeds
  in the prior calendar year across all associated accounts, and new developers qualify too. Once you
  pass $1M in the current year, "the standard commission rate will apply to future sales". If you fall
  back below $1M you re-qualify the year after. The reduced rate starts 15 days after the end of the
  fiscal month in which enrollment is approved. Enrolling requires the Account Holder, the Paid Apps
  agreement, and a list of associated accounts.
  <https://developer.apple.com/app-store/small-business-program/>
- **Subscriptions:** "During a subscriber's first year of service, you receive 70% … After a
  subscriber accumulates one year of paid service, your net revenue increases to 85%." Free trials do
  not count toward the year. A lapse of more than 60 days resets the count. "If you're currently
  enrolled in the App Store Small Business Program, you receive 85% … regardless of whether or not the
  subscription has accumulated one year of paid service."
  <https://developer.apple.com/app-store/subscriptions/>
- **Subscriptions after year one never drop below 15% on the standard App Store.** The SBP page
  mentions a "further reduced commission of 10%", but only "for developers on the alternative terms in
  the EU … and for subscriptions after their first year". The EU fee table shows that 10% is the
  *alternative payment processing* rate, not the IAP rate.
- **EU, since 1 Oct 2026:** the standard IAP rate is 26%. It is 15% for SBP members and for
  subscriptions after year one. Alternative in-app payment processing is 20%, or 10% for SBP. The
  page says the business terms cover "iOS, iPadOS, macOS, tvOS, visionOS, and watchOS apps distributed
  in EU storefronts". <https://developer.apple.com/support/dma-and-apps-in-the-eu/>,
  <https://developer.apple.com/news/?id=gmws0jgp>
- **Other storefront changes in 2026:** China's rates went from 30%/15% to 25%/12% from 15 Mar 2026
  (<https://developer.apple.com/news/?id=dadukodv>). Taiwan's standard rate went from 30% to 26% from
  31 Oct 2026 (<https://developer.apple.com/news/?id=w9mxlhek>). Both notices are titled for "iOS and
  iPadOS", so whether they apply to the Mac App Store is unverified.

### Practical reading for Znymok

Znymok would be in SBP from day one, so every MAS sale nets about 85% before tax. A direct sale
through Paddle or Stripe nets about 90–95% (third-party estimate: Stripe is about 3.4% + $0.50,
<https://keylight.dev/blog/sell-mac-app-outside-app-store/>). At the map's target of $3–5K a month,
SBP status is not at risk.

---

## 2. Purchase models and conversion evidence

### Facts: what Apple allows

| Model | Mechanism | Notes |
|---|---|---|
| Free + Pro unlock | Non-consumable IAP | Must use IAP to unlock features. "Apps may not use their own mechanisms … such as license keys" (3.1.1). You must provide a restore mechanism. |
| Free trial of a one-time unlock | $0 non-consumable named "XX-day Trial" | Before the trial starts, the app must state its duration, what stops working, and the downstream price (3.1.1). |
| Subscription | Auto-renewable IAP | Must provide "ongoing value" and last at least 7 days (3.1.2(a)). Introductory offers come in three types: free trial, pay as you go, and pay up front. A free trial can last 3 days, 1–2 weeks, 1/2/3/6 months or 1 year. Each person gets one intro offer per subscription group. |
| Lifetime + subscription hybrid | Non-consumable plus auto-renewable | "Subscriptions may be offered alongside à la carte offerings" (3.1.2). |
| Paid upfront | Paid app | Allowed. A trial is impossible, so a free Lite build plus a bundle is the old workaround. |

Sources: <https://developer.apple.com/app-store/review/guidelines/> (3.1.1, 3.1.2),
<https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-introductory-offers-for-auto-renewable-subscriptions>

- **Switching models later:** "If you are changing your existing app to a subscription-based business
  model, you should not take away the primary functionality existing users have already paid for"
  (3.1.2). `AppTransaction.originalAppVersion` tells you the version the customer first downloaded. On
  macOS it holds `CFBundleShortVersionString`, which makes grandfathering possible.
  <https://developer.apple.com/documentation/storekit/apptransaction/originalappversion>
- **New in 2026:** monthly subscriptions with a 12-month commitment
  (<https://developer.apple.com/news/?id=agq42lxe>) and multiseat business/school purchasing for
  subscriptions (<https://developer.apple.com/news/?id=yfo21auu>).

### Evidence: conversion (third-party; mostly mobile)

- **RevenueCat, State of Subscription Apps 2026** (115k+ apps; iOS, Android and web; **no macOS
  breakdown**):
  - Median day-35 download-to-paid is **10.7% for hard paywalls and 2.1% for freemium**. Retention is
    about the same (27% vs 28%).
  - Utilities download-to-trial (D30 median) is **6.5%**.
  - Productivity yearly realised LTV per payer is $24.95.
  - Short trials (under 4 days) are on the rise: 42.1% of apps used them in 2025 and 46.5% in 2026.

  <https://www.revenuecat.com/state-of-subscription-apps-2026-utilities/>,
  <https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026>
- **Freemium rule of thumb:** 1–5% of free users convert to paid. This figure is repeated widely but
  its sources are weak. Treat it as an order of magnitude only.
- **Comparable Mac screenshot apps.** These are self-reported or second-hand anecdotes compiled by
  <https://macapps.report/market>, which is a secondary aggregator:
  - Xnapper (direct): about $4–6K MRR in 2024, then sold for $150K.
  - CleanShot X before MacPaw: about $100K a year in 2019.
  - Screen Studio: about $30K a month in 2023.
  - DisplayBuddy (utility): about $1.5K MRR.

  The same page puts a "typical popular utility" at about $1–8K a month. **Unverified** against the
  original posts.
- **Mac buyers and subscriptions:** the same aggregator claims that "Mac buyers keep resisting
  subscriptions" and that the studios that grew past "micro" did so on recurring revenue. This is an
  opinion, not measured data.
- **No published lifetime-vs-subscription revenue split for a Mac utility was found.** A vendor blog
  claims lifetime options appear on 5–18% of paywalls and can cannibalise subscriptions
  (<https://www.airbridge.io/en/blog/should-you-offer-a-lifetime-subscription>). Unverified.

**Gap:** there is no public Mac-specific conversion benchmark. The only reliable numbers are mobile
(RevenueCat). The free-forever core in Znymok's roadmap is a freemium model, so the 2.1% freemium
median is the closest prior.

---

## 3. App Store search optimisation

### Facts

- **Limits:**
  - Name: 2–30 characters.
  - Subtitle: up to 30 characters.
  - Keywords: 100 **bytes**, comma-separated, each keyword more than 2 characters.
  - Promotional text: 170 characters. It does **not** affect ranking and can be changed without a
    review.
  - Description: 4,000 characters.

  <https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/>,
  <https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/>
- **Ranking:** "Search results are based on … text relevance (matches for your app's title, subtitle,
  keywords, and primary category), as well as user behavior (downloads, ratings and reviews, and
  more)." Don't repeat words that already appear in the name, subtitle or category. Primary and
  secondary categories are both indexed.
  <https://developer.apple.com/app-store/search/>
- **No keyword stuffing:** names must not include "trademarked terms, popular app names, pricing
  information" (2.3.7). You "cannot use another developer's … product name in your app's … name"
  (4.1(c)). So a name like "Znymok – CleanShot alternative" is out.
- **Categories:** Productivity covers "Apps that make a specific process or task more organized or
  efficient". Utilities covers "Apps that enable the user to solve a problem or complete a specific
  task". On Mac, the primary category decides where the app appears when users browse or filter, and
  the category set in Xcode must match the one in App Store Connect.
  <https://developer.apple.com/app-store/categories/>
- **No search volumes:** Apple publishes none. Its relative "popularity" score shows only inside
  Apple Ads, and an Apple Ads account requires "an app for iPhone or iPad", so the score is probably
  **not available for a Mac-only app** (unverified;
  <https://ads.apple.com/app-store/help/get-started/0052-solve-setup-and-access-issues>, and
  unanswered forum thread <https://developer.apple.com/forums/thread/806737>).

### Evidence: the "screenshot" query (measured here)

On 2026-11-18 the iTunes Search API returned this for `term=screenshot&entity=macSoftware&country=us`
(top 14):

- **Productivity: 10.** Snip My, Lightshot, Xnip, McShot, Snabbit, FinalShot, Skitch, SnapNDrag Pro,
  Easy Screenshot, iShot.
- **Utilities: 2.** iScreen Shoter, Snap Screenshot.
- **Photo & Video: 1.** Awesome Screenshot.
- **Graphics & Design: 1.** Monosnap.

ScreenFloat files under Photo & Video. Almost every result puts "Screenshot" in the name or subtitle.
For "screen capture" the mix is similar: 6 Productivity, 4 Utilities, 3 Photo & Video. The API does
not return search volume, and it returned 0 for rating counts.

Reading: "screenshot" is a crowded head term and mostly cheap or free clones compete for it. Long-tail
terms ("annotate", "redact", "blur", "OCR", "arrow", "hand-drawn", "markup") are more realistic. This
is an inference, not data.

**Unverified:** actual MAS search traffic for "screenshot". Measuring it needs a paid ASO tool, such as
Appfigures, AppTweak, Astro, or the Mac apps Dock and KeyASO. Their Mac popularity data is modelled,
not taken from Apple.

---

## 4. Review times and rejection reasons

### Facts

- "At least 50% of submissions in less than 24 hours and 90% in less than 48 hours." You can request
  an expedited review for a critical bug fix (include steps to reproduce) or for an event. You can
  appeal to the App Review Board, one appeal per rejected submission.
  <https://developer.apple.com/distribute/app-review/>
- More than 40% of unresolved issues fall under **2.1 App Completeness** (crashes, placeholders,
  missing info). Other common reasons Apple lists: broken support or privacy links, missing purpose
  strings, inaccurate screenshots, substandard UI, not enough lasting value, and copycats. (same page)
- **Mac-specific rules (2.4.5).** These apply directly to a menu-bar screenshot utility:
  - (i) The app must be sandboxed.
  - (iii) It must not "auto-launch … at startup or login without consent" or leave processes running
    after the user quits.
  - (iv) It must not download code.
  - (vi) It must not show a licence screen or require licence keys.
  - (vii) It "must use the Mac App Store to distribute updates", so **Sparkle is out** of the MAS
    build.
  - (viii) It must not use deprecated technologies.

  <https://developer.apple.com/app-store/review/guidelines/>
- **2.5.14:** apps "must request explicit user consent and provide a clear visual and/or audible
  indication when recording … screen recordings". This matters for the video recorder in Pro.
- **2.5.19:** no hidden or dormant features. Compile direct-only features **out** of the MAS build;
  don't just hide them behind a flag.
- **5.1.1(iv):** don't force consent to unnecessary data access, and offer alternatives where
  possible. For Znymok, ask for Screen Recording when it is needed, with a clear purpose.
- **Entitlements:** `com.apple.security.screen-capture` is not a real entitlement and MAS upload
  (ingestion) rejects it. ScreenCaptureKit needs no special entitlement beyond the user's TCC grant
  (Apple DTS, <https://developer.apple.com/forums/thread/778616>).
- **Accessibility:** a reviewer rejected an app under 2.4.5 for "using Accessibility features for
  non-accessibility purposes" (forum report). This supports the map's premise of dropping Accessibility
  in favour of Carbon hotkeys.
  <https://developer.apple.com/forums/tags/accessibility/?page=4&sortBy=newest> (anecdote)

### Evidence / anecdotes

- **ScreenFloat (Eternal Storms), July 2026:**
  - v2.3.8 was approved the same day.
  - The expedited fix was then rejected twice: first by an automated check for "placeholder or
    otherwise insufficient purpose strings", then by a human reviewer who questioned the address-book
    entitlement.
  - It was accepted on 22 July after the developer replied with the justification from App Store
    Connect's "App Sandbox Information".

  The lesson: write specific purpose strings and fill in the sandbox entitlement notes.
  <https://blog.eternalstorms.at/?p=9678>
- **Zipic** (an image compressor that left the MAS): updates took "at least 1-2 days", and more than a
  week over holidays.
  <https://fatbobman.com/en/posts/zipic-2-selling-and-distribution/>
- **2.4.5(iii) quit behaviour:** a forum report describes a rejection because a system process
  appeared to keep running after quit
  (<https://developer.apple.com/forums/thread/108433>). For Znymok, use `SMAppService` for launch at
  login and keep it opt-in.

---

## 5. Pricing tools

### Facts

- **Family Sharing:** available for non-consumables and auto-renewable subscriptions, for up to 5
  family members. "After you enable Family Sharing for an Apple In-App Purchase, you can't turn it
  off." If you enable it after a sale, family members get access through Restore. Implement the
  revocation callback.
  <https://developer.apple.com/documentation/storekit/supporting-family-sharing-in-your-app>
- **Lifetime + subscription hybrid:** allowed (3.1.2 "à la carte"). Put the subscriptions in one
  subscription group and make lifetime a separate non-consumable. Gate entitlement on either one.
- **Upgrades:**
  - Apple has no paid-upgrade pricing for one-time purchases.
  - Within a subscription group, upgrades, downgrades and crossgrades are native (3.1.2(b)), and they
    don't reset the paid-service year.
  - App bundles hold up to 10 apps and support Mac apps. A paid bundle must cost less than the sum of
    its apps, and "Complete My Bundle" credits apps already bought. This is the classic "v2 as a new
    app" upgrade route.

  <https://developer.apple.com/help/app-store-connect/create-an-app-record/create-and-submit-app-bundles>
  (contents seen only via a search excerpt; treat details as unverified).
- **Regional pricing:**
  - There are 800 price points, plus 100 more on request (up to $10,000).
  - You pick a base storefront and Apple auto-equalises the other 174 storefronts and 43 currencies,
    or you set prices per storefront manually.
  - Apple never changes your base-country price.
  - The base country is inherited by IAPs unless you set them separately.

  <https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price>. Apple applies
  periodic tax and FX adjustments, most recently on 3 Dec 2026 for Botswana, Colombia, Egypt, Rwanda
  and Türkiye (<https://developer.apple.com/news/?id=4o5ie73a>).
- **Offer codes** work for consumables, non-consumables (macOS 15+) and subscriptions. The limit is
  1M codes per quarter and codes last up to 6 months. Legacy promo codes for IAP stopped on 26 Mar
  2026. This is useful for beta testers who were promised a vote, and for press.
  <https://developer.apple.com/documentation/storekit/supporting-offer-codes-in-your-app>,
  <https://developer.apple.com/news/?id=gf6mgrs6>
- **Introductory offers** (free trial, discounted first period) exist only for auto-renewable
  subscriptions. A one-time Pro gets its trial through the 3.1.1 $0 non-consumable pattern.

---

## 6. Mixing a MAS build with a direct build

### Facts

- **Apple does not forbid selling the same app outside the MAS.** No guideline requires exclusivity.
- **Inside the MAS build:**
  - Pro must be unlockable through IAP (3.1.1).
  - It must not require licence keys or show a licence screen (2.4.5(vi)).
  - It must not "encourage users to use a purchasing method other than in-app purchase", **except on
    the United States storefront**, where "buttons, external links, or other calls to action" are
    allowed without an entitlement (3.1.1(a), 3.1.3).
  - All other storefronts prohibit steering.

  <https://developer.apple.com/app-store/review/guidelines/>
- **Outside the app:** "Developers can send communications outside of the app to their user base
  about purchasing methods other than in-app purchase" (3.1.3). Since the 2021 settlement, Apple takes
  no commission on purchases made outside the app.
  <https://www.apple.com/newsroom/2021/08/apple-us-developers-agree-to-app-store-updates/>
- **Honouring direct purchases inside the MAS build:** 3.1.3(b) Multiplatform Services lets users
  access "features they have acquired in your app on other platforms or your web site … provided those
  items are also available as in-app purchases within the app". Combined with 2.4.5(vi), an
  **account sign-in** that unlocks Pro looks permissible. A **licence-key field** in the MAS build is a
  grey area. Whether App Review accepts an optional (not required) key field is **unverified**. The
  safest design keeps licence keys out of the MAS build.
- **US link-out commission (pending):**
  - Since the April 2025 contempt order, Apple collects 0% on US link-out purchases.
  - On 13 Aug 2026 Apple asked the court for 15% (standard), 10% (renewals and partner programs) and
    **5% for SBP** apps. The court has not ruled, and the Supreme Court has agreed to hear Apple's
    appeal.
  - Whether this covers Mac App Store apps is not stated (unverified).

  <https://www.macrumors.com/2026/08/13/app-store-fees-apple-link-outs/> (secondary). The court
  filing is on the docket at <https://storage.courtlistener.com/recap/gov.uscourts.cand.364265/gov.uscourts.cand.364265.1686.0.pdf>.
- **Price parity:** no current guideline requires the same price inside and outside the MAS. That this
  was explicitly confirmed in the 2021 settlement is **unverified** from Apple's own text.

### Evidence: how existing apps handle it

- **ScreenFloat** (screenshot app, closest analogue): sold on the MAS ($14.99, one-time), on Setapp,
  and direct since Dec 2024. The developer says there is "no difference in functionality". The post
  doesn't describe a crossgrade path.
  <https://blog.eternalstorms.at/2024/12/05/screenfloat-v2-2-5-now-available-with-a-new-direct-purchase-option-in-addition-to-the-mac-app-store/>
  The prior handoff notes that ScreenFloat-style split builds keep a sandboxed core on the MAS.
- **Moom (Many Tricks):** offers a **MAS-to-direct crossgrade**. The direct app reads the MAS receipt
  file from a MAS install that has run at least once on that Mac, then issues a direct licence. Moom 4
  is direct-only, and existing MAS buyers get upgrade pricing through the crossgrade. Known problem:
  the receipt file can go "stale".
  <https://manytricks.com/moom/crossgradeinfo>
- **Rogue Amoeba (Piezo, 2017):**
  - About half of Piezo's unit sales came through the MAS.
  - After it left the store, those sales largely moved to direct.
  - Every quarter's revenue rose year over year, and each $19 sale earned "almost $5 more".

  This is one data point, from a well-known brand that drives its own traffic.
  <https://weblog.rogueamoeba.com/2017/02/10/piezos-life-outside-the-app-store/>
- **Channel split surveys** (MacPaw/Setapp; self-selected respondents):
  - 2017: 44% MAS and 56% outside.
  - A later survey: 48% MAS and 52% direct for multi-channel developers, up from 44% direct in 2023.
  - About 20% of Mac developers sell only on the MAS.

  <https://www.macrumors.com/2017/06/15/mac-app-store-developer-survey/>,
  <https://macapps.report/market> (secondary; the later figures are unverified against MacPaw).
- **The reverse direction, direct to MAS,** is generally not offered. Apple provides no way to grant a
  MAS entitlement for a direct sale except account-based unlock under 3.1.3(b), or an offer code.
  Offer codes are a plausible manual migration route (inference).

---

## 7. Name availability: "Znymok"

### Measured (iTunes Search API, 2026-11-18)

- **Search:** `term=znymok` with `entity=macSoftware`, `software` (iPhone) and `iPadSoftware`.
- **Storefronts:** US, GB, UA, DE, PL.
- **Result:** no app is named Znymok or contains the word.
  - UA, DE and PL returned 0 results.
  - US and GB returned only fuzzy, unrelated matches (Skarnik, Svátek, Ukrainian Railways and the
    like).
- **Variants:** "Znymok screenshot" returned 0. The Cyrillic "знимок" returned 0. The Ukrainian
  "Знімок" returns generic screenshot apps, none of them named that.
- **Web:** a web search for "Znymok" app found no product with that name.

### Facts about how names work

- A name can be used by "one app per localization". If another developer holds it, you need
  trademark rights to file a claim
  (<https://www.apple.com/legal/internet-services/itunes/appnamenotices/>).
  <https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app>
- Apple's docs don't say whether creating an App Store Connect record reserves a name, or for how long.
  The search API also can't see unreleased records that hold a name. **Real availability is
  confirmed only by creating the app record** (unverified until then).
- Not checked: trademark registers (USPTO, EUIPO, Ukraine) and the Google Play store.

**Recommendation:** create the App Store Connect app record named "Znymok" early. It costs nothing
and is reversible, and it is the only definitive check. Use the subtitle for keywords, for example
"Screenshot & hand-drawn markup" (30 characters).

---

## Open questions / unverified

- Whether the China and Taiwan rate cuts and the pending US link-out fee apply to Mac App Store apps.
- Whether Apple Ads can promote Mac-only apps at all.
- Actual MAS search popularity for "screenshot" and long-tail terms.
- App Review's stance on an optional licence-key field in a MAS build (3.1.3(b) vs 2.4.5(vi)).
- Mac-specific conversion data for freemium vs trial vs subscription. None is public. The closest
  benchmarks are RevenueCat's mobile figures.
