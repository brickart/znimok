# Drive the menu-bar icon with AppKit NSStatusItem, and reset the macOS icon cache when it disappears

The menu-bar item is created with an AppKit **`NSStatusItem`** owned by `AppDelegate`, not
SwiftUI's `MenuBarExtra`. `MenuBarExtra` self-terminated the app at launch *and* rendered no
icon; the AppKit status item is the reliable mechanism and is what `LSUIElement` /
`.accessory` (ADR 0005, GLOSSARY.md) assume at rest.

## The caching gotcha this ADR exists to prevent

When you change the menu-bar item structurally — migrating `MenuBarExtra` → `NSStatusItem`, or
otherwise altering the status item — **the icon can vanish entirely on the next build even
though the app is running**. The tell-tale confirmation is that temporarily changing the bundle
id makes the icon reappear: it's a cache, not a code bug.

Root cause: macOS aggressively caches the dimensions, visibility, and menu-bar position of
third-party status items **keyed by bundle id**. That state lives in `Group Containers` and is
held in RAM by the `cfprefsd` daemon. Because we deliberately keep a stable bundle id
`com.znimok.app` across rebuilds (ADR 0003), a corrupted layout entry sticks to us across every
build until the cache is purged.

The usual remedies **do not work** for this and will waste your time:
- `defaults delete com.znimok.app` — no effect
- deleting Xcode `DerivedData` — no effect
- `killall ControlCenter` alone — no effect (cfprefsd restores the broken state from RAM)

## Resolution — deep cache reset protocol

Run these sequentially in Terminal. Killing `cfprefsd` (step 3) is the critical step the
shorter recipes omit:

```bash
# 1. Delete Control Center's third-party menu-extra config
rm ~/Library/Group\ Containers/group.com.apple.controlcenter/Library/Preferences/group.com.apple.controlcenter.plist

# 2. Delete per-host visibility caches (if present)
rm ~/Library/Preferences/ByHost/com.apple.controlcenter.displayablemenuextras.*.plist

# 3. CRITICAL: flush the preferences daemon so the broken state leaves RAM
killall cfprefsd

# 4. Restart the services that render the menu bar
killall ControlCenter
killall SystemUIServer
```

Note this is distinct from the *other* known menu-bar symptom recorded in dev memory: on the
dev Mac the icon can also be "invisible" because ControlCenter is occluding a stuck
per-bundle-id slot (survives reboot; ⌘-drag the slot to fix). If ⌘-drag doesn't recover it and
the bundle-id swap test points at caching, run the protocol above.

Considered and rejected: changing the bundle id to dodge the cache — it works but resets all
TCC grants (ADR 0003) and forks our identity, trading a two-minute cache flush for a much worse
recurring cost.
