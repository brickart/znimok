# GPL-3.0 with a relicensing CLA; the repo goes public before the Friends Release

The repo is public under **GPL-3.0**, and every pull request needs a signed **CLA**
(`.github/CLA.md`, via CLA Assistant) that lets the owner relicense Contributions on any terms. It
goes public **before the Friends Release**, because `znymok.app/download` and the Sparkle updates
both point at GitHub Releases, and assets there are only reachable without a login on a public repo.
Decided in "Re-estimate the route to submission" (#127), carried out in #132.

Why: GPL blocks closed-source clones of the app. On its own it would also block the owner, since the
App Store terms conflict with GPL for third-party code and a closed Pro needs proprietary terms. The
CLA keeps both open: the owner can ship a Mac App Store build or sell Pro later without asking every
contributor again. Public repos also get free GitHub Actions minutes, macOS runners included.

## Considered and rejected

- **MIT or another permissive license:** no CLA needed, but anyone could ship a closed-source copy.
- **GPL-3.0 with no CLA:** each outside Contribution would lock the code to GPL, ruling out the
  Mac App Store and a closed Pro.
- **Keep the code private, with releases in a separate public repo:** two repos to keep in step, and
  about 2h more work before the Friends Release.
- **DMGs on Vercel Blob:** about 400 downloads fit Hobby's 10 GB transfer before it blocks for
  30 days, and Pro costs about $20–58 a month. Cloudflare R2 stays the $0 fallback.

## Consequences

- `.github/CLA.md` is the source of truth; the CLA Assistant gist must match it word for word.
- Code taken from Snapzy (BSD-3) keeps its copyright notice.
- Once public, code released under GPL-3.0 stays available under it. Relicensing later depends on
  every outside Contribution being covered by the CLA.
