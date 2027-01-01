#!/usr/bin/env bash
set -euo pipefail

# CatKeyboard iOS build & IPA export script (macOS + Xcode 15+ only)
# Usage:
#   export TEAM_ID=YOUR10CHARTEAMID
#   export EXPORT_METHOD=development   # development | ad-hoc | app-store
#   ./scripts/build_ipa.sh
#
# Prerequisites (Apple Developer Program, $99/yr):
#   1. Register App Group: group.com.catime.keyboard
#      Developer Portal -> Certificates, Identifiers & Profiles -> Identifiers -> App Groups
#   2. Register App ID: com.catime.keyboard.app and com.catime.keyboard.app.Keyboard
#      with that App Group enabled.
#   3. Install xcodegen: brew install xcodegen

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TEAM_ID="${TEAM_ID:-}"
EXPORT_METHOD="${EXPORT_METHOD:-development}"
BUNDLE_ID="com.catime.keyboard.app"
APP_GROUP="group.com.catime.keyboard"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "ERROR: iOS/IPA builds require macOS + Xcode." >&2
  exit 1
fi
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "ERROR: xcodegen not found. Install with: brew install xcodegen" >&2
  exit 1
fi
if [[ -z "$TEAM_ID" ]]; then
  echo "ERROR: set TEAM_ID=YOUR10CHARTEAMID (Apple Developer Team ID)." >&2
  exit 1
fi

# Ensure AppIcon is 1024x1024 (App Store requirement)
ICON="$ROOT/App/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
if command -v sips >/dev/null 2>&1 && [[ -f "$ICON" ]]; then
  W="$(sips -g pixelWidth "$ICON" | awk '/pixelWidth/{print $2}')"
  H="$(sips -g pixelHeight "$ICON" | awk '/pixelHeight/{print $2}')"
  if [[ "$W" != "1024" || "$H" != "1024" ]]; then
    echo "Resizing AppIcon from ${W}x${H} to 1024x1024..."
    sips -z 1024 1024 "$ICON" >/dev/null
  fi
fi

echo "==> Generating Xcode project"
xcodegen generate --spec project.yml

rm -rf "$ROOT/build"
mkdir -p "$ROOT/build/ipa"

cat > "$ROOT/build/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>${EXPORT_METHOD}</string>
    <key>teamID</key>
    <string>${TEAM_ID}</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>compileBitcode</key>
    <false/>
    <key>stripSwiftSymbols</key>
    <true/>
</dict>
</plist>
EOF

echo "==> Archiving (EXPORT_METHOD=${EXPORT_METHOD}, TEAM_ID=${TEAM_ID})"
xcodebuild \
  -project "$ROOT/CatKeyboard.xcodeproj" \
  -scheme CatKeyboard \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$ROOT/build/CatKeyboard.xcarchive" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CODE_SIGN_STYLE=Automatic \
  clean archive

echo "==> Exporting IPA"
xcodebuild \
  -exportArchive \
  -archivePath "$ROOT/build/CatKeyboard.xcarchive" \
  -exportPath "$ROOT/build/ipa" \
  -exportOptionsPlist "$ROOT/build/ExportOptions.plist" \
  DEVELOPMENT_TEAM="$TEAM_ID"

echo "==> Done"
find "$ROOT/build/ipa" -name "*.ipa" -maxdepth 1 -print
echo "App Group: ${APP_GROUP} | Bundle ID: ${BUNDLE_ID}"
