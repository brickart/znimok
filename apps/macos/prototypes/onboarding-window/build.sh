#!/bin/zsh
# PROTOTYPE build — throwaway (#124). Produces a sandboxed, signed OnboardingPrototype.app here.
#   ./build.sh          build + sign (universal, macOS 14+)
#   ./build.sh run      build, then open it
set -euo pipefail
cd "${0:A:h}"
APP=OnboardingPrototype.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "../../znymok/Editor/Resources/Fonts/PlaypenSans[wght].ttf" "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.brickart.znymok.prototype.onboarding-window</string>
  <key>CFBundleName</key><string>OnboardingPrototype</string>
  <key>CFBundleExecutable</key><string>OnboardingPrototype</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST

cat > proto.entitlements <<'ENT'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>com.apple.security.app-sandbox</key><true/>
</dict></plist>
ENT

SRC=(main.swift Model.swift Sketch.swift Steps.swift VariantA.swift VariantB.swift VariantC.swift VariantsRail.swift VariantsStepper.swift VariantsTitlebar.swift VariantsRadical.swift)
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target $arch-apple-macos14.0 -o "$APP/Contents/MacOS/OnboardingPrototype.$arch" $SRC
done
lipo -create -output "$APP/Contents/MacOS/OnboardingPrototype" "$APP"/Contents/MacOS/OnboardingPrototype.{arm64,x86_64}
rm "$APP"/Contents/MacOS/OnboardingPrototype.{arm64,x86_64}

xattr -cr "$APP"
codesign --force --options runtime --timestamp=none --entitlements proto.entitlements --sign "${SIGN_IDENTITY:-Apple Development}" "$APP"
codesign -d --entitlements - "$APP" 2>/dev/null | grep -q app-sandbox && echo "✅ signed with App Sandbox: $PWD/$APP"
ditto -c -k --keepParent "$APP" OnboardingPrototype.zip && echo "📦 $PWD/OnboardingPrototype.zip (for a clean VM)"
[[ "${1:-}" == run ]] && open "$APP"
true
