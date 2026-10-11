#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP_VERSION="${1:-0.1.0}"
BUILD_NUMBER="${2:-1}"

BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"
APP="$ROOT/build/LayaLocal.app"

python3 - "$APP" <<'PY'
import shutil
import sys
shutil.rmtree(sys.argv[1], ignore_errors=True)
PY

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/LayaLocal" "$APP/Contents/MacOS/LayaLocal"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/THIRD_PARTY_LICENSES.md" "$APP/Contents/Resources/THIRD_PARTY_LICENSES.md"
cp -R "$ROOT/sidecar/dist/laya-sidecar" "$APP/Contents/Resources/laya-sidecar"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"

chmod +x "$APP/Contents/MacOS/LayaLocal"
chmod +x "$APP/Contents/Resources/laya-sidecar/laya-sidecar"

# Ad-hoc signature for local testing only. This is not notarization.
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
xattr -cr "$APP" >/dev/null 2>&1 || true

echo "Assembled: $APP"
