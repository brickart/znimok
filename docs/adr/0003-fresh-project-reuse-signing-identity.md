# Brand-new Xcode project, but reuse bundle id + signing identity

We replaced the legacy app with a freshly authored, minimal Xcode project at
`apps/macos/znymok.xcodeproj` (scheme `Znymok`) rather than editing the old one, to get a
clean slate we fully understand. To avoid re-triggering the known TCC gotcha — macOS ties
Screen Recording grants to bundle id + signing identity, and ad-hoc/changed signing orphans
those grants on rebuild — the new project deliberately keeps the **same bundle id
`com.znymok.app`** and **`DEVELOPMENT_TEAM = LS4795RTJB`** (the team embedded in the
signature), and re-applies the menu-bar/screen-recording build settings
(`LSUIElement`, `NSScreenCaptureUsageDescription`, hardened runtime). The project file name
and scheme were preserved so `scripts/build-dmg.sh` and `.github/workflows/macos-release.yml`
keep working untouched.

Considered and rejected: keeping the legacy `.xcodeproj` and only wiping source (less clean),
and a fully fresh bundle id (would reset all TCC grants and noise up Layer 1 testing). Note:
the legacy test target used a different team (`XKH6SKT57G`); the new project unifies both
targets on `LS4795RTJB`.
