#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/LayaLocal.app"
DMG="$ROOT/build/LayaLocal.dmg"

[[ -x "$APP/Contents/MacOS/LayaLocal" ]] || { echo "missing app executable"; exit 1; }
[[ -x "$APP/Contents/Resources/laya-sidecar/laya-sidecar" ]] || { echo "missing sidecar"; exit 1; }

codesign --verify --deep --strict "$APP"
hdiutil verify "$DMG" >/dev/null

TEST_DIR="$(mktemp -d /tmp/layalocal-verify.XXXXXX)"
trap 'rm -rf "$TEST_DIR"' EXIT

"$APP/Contents/Resources/laya-sidecar/laya-sidecar" status --data-dir "$TEST_DIR"
"$APP/Contents/Resources/laya-sidecar/laya-sidecar" list --data-dir "$TEST_DIR"

echo "Verified: $APP"
echo "Verified: $DMG"
