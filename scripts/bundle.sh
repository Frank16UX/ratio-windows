#!/usr/bin/env bash
# Builds Ratio Windows with SwiftPM and wraps it into a signed .app bundle.
#
#   scripts/bundle.sh                       # release build → build.noindex/Ratio Windows.app
#   CONFIG=debug scripts/bundle.sh          # debug build
#   RW_VERSION=0.1.1 RW_BUILD=7 scripts/bundle.sh   # a release build
#
# Signing: uses the stable local identity made by scripts/create-dev-cert.sh
# when present. That matters: macOS ties the Accessibility permission to the
# code signature, so an ad-hoc build loses it on every rebuild or update.
set -euo pipefail

CONFIG="${CONFIG:-release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build.noindex/Ratio Windows.app"
IDENTITY="${RW_SIGN_IDENTITY:-Ratio Windows Development}"

echo "▸ Building ($CONFIG)…"
swift build -c "$CONFIG" --arch arm64 --package-path "$ROOT" --product RatioWindows
BIN_DIR="$(swift build -c "$CONFIG" --arch arm64 --package-path "$ROOT" --show-bin-path)"

echo "▸ Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/RatioWindows" "$APP/Contents/MacOS/RatioWindows"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
if [[ -n "${RW_VERSION:-}" ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $RW_VERSION" "$APP/Contents/Info.plist"
fi
if [[ -n "${RW_BUILD:-}" ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $RW_BUILD" "$APP/Contents/Info.plist"
fi
if [[ -f "$ROOT/Resources/AppIcon.icns" ]]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

if security find-identity -p codesigning 2>/dev/null | grep -q "\"$IDENTITY\""; then
  SIGN="$IDENTITY"
else
  SIGN="-"
  echo "⚠︎ Signing identity \"$IDENTITY\" not found, using ad-hoc signing."
  echo "  The Accessibility permission will reset on every rebuild. Run: make cert"
fi

echo "▸ Signing with: $SIGN"
codesign --force --options runtime --timestamp=none --sign "$SIGN" "$APP"
codesign --verify --strict "$APP"

echo "✓ $APP"
