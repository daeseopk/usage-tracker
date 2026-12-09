#!/usr/bin/env bash
# Builds a universal (arm64 + x86_64) release binary and wraps it in an ad-hoc signed
# .app bundle at build/Usage Tracker.app
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/Usage Tracker.app"
BUILD_ARGS=(--package-path "$ROOT" -c release --arch arm64 --arch x86_64)

swift build "${BUILD_ARGS[@]}"
BIN="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)/UsageTracker"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/UsageTracker"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

# Ad-hoc signature: runs locally; downloaded copies need the Gatekeeper step in README.
codesign --force --sign - "$APP"

echo "Built: $APP"
