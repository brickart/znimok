---
status: superseded by ADR-0021
---

# Auto-update feed lives on znymok.app; DMGs stay on GitHub Releases

Sparkle's update feed is served from a Znymok-owned URL (`https://znymok.app/appcast.xml`,
a static file in `apps/web/public/` updated by the `v*`-tag release job), while each appcast
entry's `<enclosure>` points at the **notarized DMG asset on GitHub Releases**. GitHub keeps
hosting the large binaries for free (the release workflow already uploads them there); we own
only the small XML feed.

We split it this way because **`SUFeedURL` is baked into every shipped build and can never be
changed for already-installed apps** — an installed v0.1 checks that exact URL forever, so the
feed URL must live on infrastructure we control for the life of the product. A GitHub-hosted
feed URL (`*.github.io` / `raw.githubusercontent.com`) would mortgage that forever-URL to a
domain we don't fully own; putting it on `znymok.app` lets us re-point or rebrand later via a
redirect we control. DMG hosting carries no such lock-in (the URL is just an `<enclosure>` we
rewrite each release), so it stays on free GitHub storage.

## Considered and rejected

- **Everything on GitHub** (feed + DMG) — zero new hosting, but the forever-`SUFeedURL` ends up
  on a domain we don't own; a future rebrand off GitHub means perpetually maintaining a redirect
  from someone else's URL. Rejected for the lock-in on the one URL that is unchangeable.
- **Everything on our own infra** (feed + DMG behind znymok.app) — maximum control, but needs
  real large-binary hosting (R2/S3) for no benefit over keeping DMGs on GitHub.

## Consequences

- Updates require a second signature beyond Apple notarization: an **EdDSA** signature per
  release (public key in `Info.plist`, private key in CI secrets). The tag job runs `sign_update`
  on the DMG and appends an `<item>` to the committed `apps/web/public/appcast.xml`.
- The release job gains repo-write permission to commit the updated appcast; Vercel then serves it.
