#!/usr/bin/env bash
# Publishes a GitHub release with build.noindex/RatioWindows.dmg attached.
#
#   scripts/release.sh
#
# The "Release" GitHub workflow runs this on every push to main
# (.github/workflows/release.yml); you can also run it from your Mac.
# The version comes from scripts/next-version.sh. Needs the GitHub CLI.
#
# Releases must be signed with the stable "Ratio Windows Development" identity:
# the Accessibility permission is tied to that signature, so a release signed
# any other way would make everyone turn the permission on again.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build.noindex/Ratio Windows.app"
DMG="$ROOT/build.noindex/RatioWindows.dmg"
IDENTITY="${RW_SIGN_IDENTITY:-Ratio Windows Development}"

command -v gh >/dev/null || { echo "✗ GitHub CLI not found (brew install gh)" >&2; exit 1; }
if [[ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]]; then
  echo "✗ Working tree has uncommitted changes; commit them first." >&2
  exit 1
fi

# Tags made by `gh release create` exist only on GitHub until fetched; without
# them next-version.sh would pick a version that's already released.
git -C "$ROOT" fetch --tags --quiet origin

VERSION="${RW_VERSION:-$(bash "$ROOT/scripts/next-version.sh")}"
TAG="v$VERSION"
if gh release view "$TAG" >/dev/null 2>&1; then
  echo "✗ Release $TAG already exists." >&2
  exit 1
fi
if ! security find-identity -p codesigning 2>/dev/null | grep -q "\"$IDENTITY\""; then
  echo "✗ Signing identity \"$IDENTITY\" not found. Releases must not be ad-hoc signed. Run: make cert" >&2
  exit 1
fi

RW_VERSION="$VERSION" RW_BUILD="${RW_BUILD:-$(git -C "$ROOT" rev-list --count HEAD)}" \
  bash "$ROOT/scripts/package-dmg.sh"

# Pin releases to one certificate once it's known (RW_CERT_SHA1), so a release
# can't silently ship with a different signature.
if [[ -n "${RW_CERT_SHA1:-}" ]]; then
  LEAF="$(codesign -dr - "$APP" 2>&1 | sed -n 's/.*certificate leaf = H"\([0-9a-fA-F]*\)".*/\1/p' | tr '[:lower:]' '[:upper:]')"
  if [[ "$LEAF" != "$RW_CERT_SHA1" ]]; then
    echo "✗ App is signed by certificate ${LEAF:-ad-hoc}, expected $RW_CERT_SHA1." >&2
    exit 1
  fi
fi

echo "▸ Publishing $TAG"
gh release create "$TAG" "$DMG" \
  --target "$(git -C "$ROOT" rev-parse HEAD)" \
  --title "Ratio Windows $VERSION" \
  --generate-notes

echo "✓ Released $TAG"
