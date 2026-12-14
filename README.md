# Znymok

An indie macOS capture app for preparing screenshots to share, distributed as a DMG, with a
companion website. Product language lives in [`GLOSSARY.md`](./GLOSSARY.md) and decisions in
[`docs/adr/`](./docs/adr/). See also [`docs/vision.md`](./docs/vision.md) and
[`docs/roadmap.md`](./docs/roadmap.md).

## Monorepo layout

```
apps/
  web/      Next.js web app (TypeScript, deployed to Vercel)
  macos/    Native macOS app (Swift/SwiftUI, distributed as DMG)
packages/
  types/    Shared TypeScript types (web only for now)
scripts/
  build-dmg.sh   Builds, notarizes, and packages the macOS app
```

pnpm workspaces + Turborepo: `pnpm dev:web`, `pnpm build`, `pnpm lint`, `pnpm test`.

## apps/web

- Next.js App Router, Tailwind CSS 4, TypeScript 5
- Deployed to Vercel via Turborepo remote cache

## apps/macos

- Swift 5 / SwiftUI, macOS 14+ deployment target, built against the latest SDK. Apple
  Intelligence features are gated to macOS 26+ via `if #available` (ADR 0005).
- App target **Znymok** (scheme `Znymok`); unit-test target **ZnymokTests** (`znymokTests/`)
- Bundle ID `com.znymok.app`
- Runs as a menu bar utility (`LSUIElement`; `.accessory` at rest, Dock icon only while a window
  is open). The menu-bar icon is an AppKit `NSStatusItem`, not SwiftUI `MenuBarExtra`. If it
  vanishes after a build, the macOS bundle-id icon cache is the cause: see ADR 0006 for the reset protocol.
- Source is organized **feature-first**: each feature owns a pure `Core/`, a thin `Live/` shell
  and `UI/`, with `App/` as the composition root and `Shared/` for cross-cutting code (ADR 0004).
- Built and notarized by `scripts/build-dmg.sh`; released via `.github/workflows/macos-release.yml`
  on `v*` tags.

## Shared code

`packages/types` is TypeScript-only. The macOS app mirrors API shapes manually using Swift
`Codable` structs. There is no shared contract layer yet.

## License

Znymok is licensed under [GPL-3.0](./LICENSE). Contributions require signing the
[Contributor License Agreement](./.github/CLA.md); see [`CONTRIBUTING.md`](./CONTRIBUTING.md).
