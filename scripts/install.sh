#!/usr/bin/env bash
# Installs (or updates) Ratio Windows from the latest GitHub release.
#
#   curl -fsSL https://raw.githubusercontent.com/Frank16UX/ratio-windows/main/scripts/install.sh | bash
#
# Options (environment):
#   RATIOWINDOWS_VERSION=v0.1.0       install a specific release instead of the latest
#   RATIOWINDOWS_DIR=~/Applications   install somewhere other than /Applications
#
# Files downloaded with curl aren't quarantined, so the app opens without the
# Gatekeeper "unidentified developer" prompt the DMG gets from a browser.
set -euo pipefail

REPO="Frank16UX/ratio-windows"
BUNDLE_ID="com.franklinperez.RatioWindows"
DEST_DIR="${RATIOWINDOWS_DIR:-/Applications}"
DEST="$DEST_DIR/Ratio Windows.app"

if [[ -n "${RATIOWINDOWS_VERSION:-}" ]]; then
  URL="https://github.com/$REPO/releases/download/$RATIOWINDOWS_VERSION/RatioWindows.dmg"
else
  URL="https://github.com/$REPO/releases/latest/download/RatioWindows.dmg"
fi

say()  { printf '\033[1m▸ %s\033[0m\n' "$*"; }
fail() { printf '\033[31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

[[ "$(uname -s)" == "Darwin" ]] || fail "Ratio Windows is a macOS app."
[[ "$(uname -m)" == "arm64" ]]  || fail "Ratio Windows needs an Apple Silicon Mac."
MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
(( MAJOR >= 13 )) || fail "Ratio Windows needs macOS 13 or later (this Mac has $(sw_vers -productVersion))."

TMP="$(mktemp -d)"
MOUNT="$TMP/mount"
cleanup() {
  hdiutil detach -quiet "$MOUNT" 2>/dev/null || true
  rm -rf "$TMP"
}
trap cleanup EXIT

say "Downloading $URL"
curl -fL --progress-bar -o "$TMP/RatioWindows.dmg" "$URL" || fail "Download failed. Is there a published release?"

mkdir -p "$MOUNT"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$MOUNT" "$TMP/RatioWindows.dmg"
[[ -d "$MOUNT/Ratio Windows.app" ]] || fail "The disk image doesn't contain Ratio Windows.app."

if pgrep -xq RatioWindows; then
  say "Quitting the running Ratio Windows"
  osascript -e "tell application id \"$BUNDLE_ID\" to quit" 2>/dev/null || true
  for _ in {1..20}; do pgrep -xq RatioWindows || break; sleep 0.25; done
  pkill -x RatioWindows 2>/dev/null || true
fi

SUDO=""
mkdir -p "$DEST_DIR" 2>/dev/null || true
if [[ ! -w "$DEST_DIR" ]] || { [[ -e "$DEST" ]] && [[ ! -w "$DEST" ]]; }; then
  say "Administrator password needed to write to $DEST_DIR"
  SUDO="sudo"
fi

say "Installing to $DEST"
$SUDO rm -rf "$DEST"
$SUDO ditto "$MOUNT/Ratio Windows.app" "$DEST"
$SUDO xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$DEST/Contents/Info.plist")"
printf '\033[32m✓ Ratio Windows %s installed.\033[0m Look for the aspect ratio icon in the menu bar.\n' "$VERSION"
printf '  First time? Allow it under System Settings → Privacy & Security → Accessibility.\n'
open "$DEST"
