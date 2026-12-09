#!/usr/bin/env bash
# Builds the app, zips it, tags v<CFBundleShortVersionString> and publishes a GitHub Release.
# Requires: gh (logged in). Bump the version in Resources/Info.plist before running.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
TAG="v$VERSION"
ZIP="$ROOT/build/UsageTracker-$TAG.zip"

if [[ -n "$(git -C "$ROOT" status --porcelain)" ]]; then
    echo "Working tree is not clean. Commit first." >&2
    exit 1
fi
if git -C "$ROOT" rev-parse "$TAG" >/dev/null 2>&1; then
    echo "Tag $TAG already exists. Bump CFBundleShortVersionString in Resources/Info.plist." >&2
    exit 1
fi

"$ROOT/scripts/bundle.sh"
rm -f "$ZIP"
# ditto keeps the bundle structure and signature intact (plain zip can break them).
ditto -c -k --keepParent "$ROOT/build/Usage Tracker.app" "$ZIP"

gh release create "$TAG" "$ZIP" \
    --repo daeseopk/usage-tracker \
    --target main \
    --title "Usage Tracker $TAG" \
    --notes "macOS 14+ · Universal (Apple Silicon / Intel). 설치 방법은 README를 참고하세요."

echo "Released $TAG"
