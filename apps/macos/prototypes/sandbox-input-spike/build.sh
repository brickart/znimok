#!/bin/zsh
# PROTOTYPE build — throwaway. Produces a sandboxed, signed SandboxInputSpike.app next to this script.
set -euo pipefail
cd "${0:A:h}"
APP=SandboxInputSpike.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.brickart.znymok.prototype.sandbox-input-spike</string>
  <key>CFBundleName</key><string>SandboxInputSpike</string>
  <key>CFBundleExecutable</key><string>SandboxInputSpike</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST

cat > spike.entitlements <<'ENT'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>com.apple.security.app-sandbox</key><true/>
</dict></plist>
ENT

swiftc -O -swift-version 5 -target arm64-apple-macos14.0 -o "$APP/Contents/MacOS/SandboxInputSpike.arm64" main.swift
swiftc -O -swift-version 5 -target x86_64-apple-macos14.0 -o "$APP/Contents/MacOS/SandboxInputSpike.x86_64" main.swift
lipo -create -output "$APP/Contents/MacOS/SandboxInputSpike" "$APP"/Contents/MacOS/SandboxInputSpike.{arm64,x86_64}
rm "$APP"/Contents/MacOS/SandboxInputSpike.{arm64,x86_64}

xattr -cr "$APP"
IDENTITY="${SIGN_IDENTITY:-Apple Development}"
codesign --force --options runtime --timestamp=none --entitlements spike.entitlements --sign "$IDENTITY" "$APP"
codesign -d --entitlements - "$APP" 2>/dev/null | grep -q app-sandbox && echo "✅ signed with App Sandbox: $PWD/$APP"
ditto -c -k --keepParent "$APP" SandboxInputSpike.zip && echo "📦 $PWD/SandboxInputSpike.zip (copy to the VM)"
