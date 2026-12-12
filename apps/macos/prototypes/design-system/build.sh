#!/bin/zsh
# PROTOTYPE build — throwaway (#130). Produces DesignSystemPrototype.app here (unsandboxed, ad-hoc signed).
#   ./build.sh          build
#   ./build.sh run      build, then open it
#   ./build.sh snap     build, then write snapshots/<variant>-<light|dark>.png
set -euo pipefail
cd "${0:A:h}"
APP=DesignSystemPrototype.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "../../znymok/Editor/Resources/Fonts/PlaypenSans[wght].ttf" "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.brickart.znymok.prototype.design-system</string>
  <key>CFBundleName</key><string>DesignSystemPrototype</string>
  <key>CFBundleExecutable</key><string>DesignSystemPrototype</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
swiftc -O -swift-version 5 -target arm64-apple-macos14.0 -o "$APP/Contents/MacOS/DesignSystemPrototype" main.swift Sketch.swift Components.swift Sheet.swift
xattr -cr "$APP"; codesign --force --sign - "$APP" >/dev/null 2>&1 || echo "(ad-hoc codesign skipped)"
echo "✅ $PWD/$APP"
case "${1:-}" in
  run) open "$APP" ;;
  snap) "$APP/Contents/MacOS/DesignSystemPrototype" --snapshot "$PWD/snapshots" ;;
esac
