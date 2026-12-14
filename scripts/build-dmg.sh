#!/usr/bin/env bash
# Builds, notarizes, and packages the macOS app as a DMG.
# Usage: ./scripts/build-dmg.sh [version]
#
# Required env vars:
#   APPLE_ID            - Apple ID for notarization
#   APPLE_APP_PASSWORD  - App-specific password
#   APPLE_TEAM_ID       - Developer team ID
#   DEVELOPER_ID        - "Developer ID Application: Name (TEAMID)"
# Optional env vars:
#   SENTRY_DSN          - Sentry DSN injected into Info.plist at build time;
#                         leave empty in local dev (crash reporting stays inactive)

set -euo pipefail

VERSION="${1:-$(git describe --tags --abbrev=0)}"
SCHEME="Znimok"
ARCHIVE_PATH="apps/macos/.build/${SCHEME}.xcarchive"
EXPORT_PATH="apps/macos/.build/export"
DMG_NAME="${SCHEME}-${VERSION}.dmg"

echo "→ Building ${SCHEME} ${VERSION}"

xcodebuild archive \
  -project "apps/macos/znimok.xcodeproj" \
  -scheme "${SCHEME}" \
  -configuration Release \
  -archivePath "${ARCHIVE_PATH}" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="${DEVELOPER_ID}" \
  SENTRY_DSN="${SENTRY_DSN:-}"

xcodebuild -exportArchive \
  -archivePath "${ARCHIVE_PATH}" \
  -exportPath "${EXPORT_PATH}" \
  -exportOptionsPlist "scripts/ExportOptions.plist"

echo "→ Notarizing"
xcrun notarytool submit "${EXPORT_PATH}/${SCHEME}.app" \
  --apple-id "${APPLE_ID}" \
  --password "${APPLE_APP_PASSWORD}" \
  --team-id "${APPLE_TEAM_ID}" \
  --wait

echo "→ Stapling"
xcrun stapler staple "${EXPORT_PATH}/${SCHEME}.app"

echo "→ Creating DMG: ${DMG_NAME}"
hdiutil create \
  -volname "${SCHEME}" \
  -srcfolder "${EXPORT_PATH}/${SCHEME}.app" \
  -ov -format UDZO \
  "apps/macos/.build/${DMG_NAME}"

echo "✓ Done: apps/macos/.build/${DMG_NAME}"
