# Znymok — Domain Context

Znymok is an indie macOS screenshot app distributed as a DMG. It has a companion web presence.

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

## apps/web

- Next.js App Router, Tailwind CSS 4, TypeScript 5
- Deployed to Vercel via Turborepo remote cache

## apps/macos

- Swift 5 / SwiftUI, macOS 13+ deployment target
- App target: **Znymok** (scheme: `Znymok`); unit-test target: **ZnymokTests** (`znymokTests/`)
- Bundle ID: `com.znymok.app`
- Runs as a menu bar utility (`LSUIElement`, no Dock icon)
- Source layout inside `znymok/`:
  - `ZnymokApp.swift` — `@main` entry point; hosts the `MenuBarExtra`
  - `AppShell/` — UI-agnostic app coordinator (`AppShell`) with its production wiring (`LiveAppShell`) and the `EditorSession` model
  - `MenuBar/MenuBarContent.swift` — menu bar menu (Take Screenshot, Preferences, Quit)
  - `Features/Screenshot/` — screenshot capture UI and view model
  - `Services/ScreenshotService.swift` — screen capture logic
- Built and notarized by `scripts/build-dmg.sh`; released via `.github/workflows/macos-release.yml` on `v*` tags

## Shared code

`packages/types` is TypeScript-only. The macOS app mirrors API shapes manually using Swift `Codable` structs. No shared contract layer yet.
