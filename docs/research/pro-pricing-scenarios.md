# Pro pricing scenarios

Asset of "Grilling · Pro bundle and pricing on the Mac App Store" (#112). Worked on 2026-11-19.
The decision is in ADR 0022. Every number here is an estimate. Conversion rates are mobile proxies
(RevenueCat 2026); there is no public Mac data.

**The goal:** $3–5K a month **after** Apple's 15% (Small Business Program), at month 12.

## Sales needed per month

| Pro price | You keep per sale | Sales for $3K | Sales for $5K |
|---|---|---|---|
| $14.99 | $12.74 | 235 | 392 |
| $19.99 | $16.99 | 177 | 294 |
| $24.99 | $21.24 | 141 | 235 |
| $29.99 | $25.49 | 118 | 196 |

## Downloads needed per month, by model

| Model | Conversion | $19.99: $3K / $5K | $29.99: $3K / $5K |
|---|---|---|---|
| Free + one-time Pro, weak upsell | 2% | 8.8K / 14.7K | 5.9K / 9.8K |
| Free + one-time Pro, strong in-app upsell | 5% | 3.5K / 5.9K | 2.4K / 3.9K |
| 14-day trial, then hard paywall | 10% | 1.8K / 2.9K | 1.2K / 2.0K |

## Models where buyers pay again, at about 150 new sales a month

| Model | Year 1 | Month 13 onwards |
|---|---|---|
| One-time $29.99 | about $3.8K/month | Same, new sales only |
| CleanShot-style: $29.99, renewal $14.99/year, 30% renew | about $3.8K/month | +$570/month |
| Same, 50% renew | about $3.8K/month | +$960/month |
| Yearly subscription $19.99 | Same cash as a $19.99 one-time sale, but fewer buyers | Renewals start |

The CleanShot model can't carry over literally: the Mac App Store pushes every update to everyone.
Its closest copy is a yearly subscription with a perpetual fallback, which needs a release-date gate
on every Pro feature. App Review's view of that pattern wasn't checked.

**What this shows:** in year one the model barely changes the money. What changes it is the number
of downloads, and whether the price is $25–30 rather than $15–20.

## Three different models (designed by subagents)

| | Sketchbook Shelf | Free Hands, Paid Policy | Free Tool, Yearly Studio |
|---|---|---|---|
| **Pitch** | The core app is free. Payers collect small packs of looks and tools, so the shelf grows with every release. | Free for individuals. Companies pay per seat for rules that keep pasted screenshots safe and on-brand. | A free app, plus a paid "Studio" app each January with that year's big features. |
| **Who pays** | Individuals, many small purchases each | Companies, through their IT team | Individuals, once a year |
| **Products** | Style packs $2.99 · power features $3.99–5.99 · Everything Bundle $29.99 · a $12.99/year pass that keeps everything released that year | Team seat $6/month or $60/year, minimum 3 seats (2026 multiseat business purchasing) · optional $9.99 Supporter purchase | Studio 2027 at $34.99 ($24.99 launch week) · a two-year bundle at $49.99 with cheap upgrades for previous owners |
| **What it needs built** | Font, roughness and sticker packs (QA/Support/Dev), Backdrop, scrolling capture, previews of packs on your own screenshot | A policy file delivered by IT, company Secret Detection rules, blocking export until secrets are hidden, a locked brand style, a local audit log | A second app with its own store page, a new edition every year, batch redaction, templates |
| **Downloads/month for about $4K** | ~4,400 | ~4,500, but only after a big free user base builds up | ~2,200 for the steady tail, plus launch spikes |
| **Realistic year one** | ~$4K/month | $1–2.2K/month | ~$4.7K/month on average, but only ~$2.7K/month outside launch spikes |
| **Biggest risk** | You have to keep shipping packs, and it can feel nickel-and-dime | Selling to companies alone, and an unproven purchasing flow | App Review 4.3 can reject a free/paid pair of the same app |

### Scores (1–5, higher is better)

| | Year-one revenue | Brand fit | Build cost (5 = cheap) | App Review safety | User goodwill | Total |
|---|:-:|:-:|:-:|:-:|:-:|:-:|
| Free + one-time Pro (baseline) | 3 | 4 | 5 | 5 | 4 | **21** |
| Sketchbook Shelf | 3 | 4 | 3 | 4 | 3 | 17 |
| Free Hands, Paid Policy | 2 | 5 | 3 | 4 | 5 | 19 |
| Free Tool, Yearly Studio | 3 | 4 | 3 | 2 | 4 | 16 |

The pay-what-you-want and tip-jar variant was rejected. At about $4.25 per tip, $4K a month needs
roughly 100–190K monthly active users.

**What these show:** no model gets around download volume. Every one needs about 2–5K downloads a
month. The radical models work better added on top of Pro later than used instead of it.
