# Pro is one one-time unlock; Secret Detection stays free

Znymok is a free app with a single non-consumable **Pro** in-app purchase, live from the **Public
Launch** (1.0.0). **TestFlight Beta** builds (0.x) unlock everything. Free covers every capture mode,
every annotation tool in the **Hand-Drawn Style**, **Manual Redaction**, **Secret Detection** with its
built-in rules, and every export path. Pro adds OCR, **Clean Style**, **Custom Secret Rules** and
**Backdrop**. The Pro line is fixed before launch, and a feature never moves from free into Pro.
Family Sharing stays off.

Why: the Mac App Store has no paid upgrades and no way to stop updates, so CleanShot's "one year of
updates, then renew" can't carry over. Its closest copy, a yearly subscription with a perpetual
fallback, needs a release-date gate on every Pro feature and only starts paying in year two.
Subscriptions also need "ongoing value" (3.1.2(a)), which is hard to argue for an app with no server,
and reviewers in this category punish them. In year one the purchase model barely changes the money;
download volume and a $20–30 price do. Secret Detection is in the promise ("hide the secrets"), so
paywalling it would read as bait. Family Sharing can be turned on later but never off again.

## Considered and rejected

- **Subscription, or a lifetime unlock plus a subscription:** the same cash in year one, fewer buyers,
  and a weak ongoing-value case.
- **Secret Detection in Pro, with a "secrets found" badge as the upsell:** a stronger upsell, but it
  paywalls the headline promise.
- **Style packs, team seats, yearly paid editions:** see `docs/research/pro-pricing-scenarios.md`.
  Packs and team seats stay open as ways to earn alongside Pro later (`docs/feature-ideas.md`). Yearly
  editions are rejected because of the 4.3 risk for a free/paid pair of apps.

## Consequences

- Every buyer gets every future Pro feature. A large later feature, such as video, is sold as its
  own separate purchase or app, not by charging Pro buyers again.
- The licensing layer is StoreKit 2 with one non-consumable plus restore, built before the
  late-January 2027 submission.
