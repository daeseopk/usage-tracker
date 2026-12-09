#!/usr/bin/env bash
# Builds a release binary and wraps it in an ad-hoc signed .app bundle at build/Usage Tracker.app
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/Usage Tracker.app"

swift build --package-path "$ROOT" -c release
BIN="$(swift build --package-path "$ROOT" -c release --show-bin-path)/UsageTracker"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/UsageTracker"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

# Ad-hoc signature: enough to run locally, not for distribution.
codesign --force --sign - "$APP"

echo "Built: $APP"
