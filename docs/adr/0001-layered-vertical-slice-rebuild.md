# Rebuild Znimok in vertical feature layers with a core/shell split

The first agent-built version of the macOS app didn't work, grew unwieldy, and became
untrusted because autonomous agents implemented many features at once. We are rebuilding
from an empty project in five **vertical feature layers** (1: permissions + skeleton +
full-screen capture; 2: region overlay; 3: canvas editor + basic tools; 4: more tools incl.
blur rectangle; 5: Apple Intelligence features). Each layer is independently runnable, and
internally split into a **pure-Swift, test-first domain core** and a **thin SwiftUI/AppKit
shell** — the core is verifiable without launching the app, which is the main defense against
the "tangled code that silently doesn't work" failure of the first attempt. A layer is not
"done" until it has been run by hand.

The product definition is *not* being rewritten: `docs/vision.md` and `GLOSSARY.md` remain
canonical, and the existing `docs/prd-macos-mvp.md` is the quarry from which per-layer PRDs
are sliced just-in-time.
