#!/usr/bin/env bash
# Builds "Ratio Windows.app" into ./build. Needs the Xcode Command Line Tools
# (run `xcode-select --install` once if `swift` is missing).
#
#   ./scripts/build-app.sh            build the app
#   ./scripts/build-app.sh --open     build it and launch it
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Ratio Windows.app"
BUNDLE_ID="local.ratiowindows.app"

echo "Building…"
swift build -c release --product RatioWindows
BIN="$(swift build -c release --show-bin-path)/RatioWindows"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/RatioWindows"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Ad-hoc signature: enough to run on this Mac. It changes on every build,
# which is why macOS forgets the Accessibility permission after a rebuild.
codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"

echo "Built: $APP"
echo "Tip: after a rebuild, clear the old permission with: tccutil reset Accessibility $BUNDLE_ID"

if [[ "${1:-}" == "--open" ]]; then
    pkill -x RatioWindows 2>/dev/null || true
    open "$APP"
fi
