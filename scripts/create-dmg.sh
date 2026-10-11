#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/LayaLocal.app"
DMG="$ROOT/build/LayaLocal.dmg"
APP_VERSION="${LAYA_APP_VERSION:-}"
VERSIONED_DMG="$ROOT/build/LayaLocal${APP_VERSION:+-$APP_VERSION}.dmg"
STAGING="$(mktemp -d /tmp/layalocal-dmg.XXXXXX)"
trap 'rm -rf "$STAGING"' EXIT

python3 - "$DMG" <<'PY'
import os
import sys
try:
    os.unlink(sys.argv[1])
except FileNotFoundError:
    pass
PY

ditto "$APP" "$STAGING/LayaLocal.app"
ln -s /Applications "$STAGING/Applications"

hdiutil create \
  -volname "LayaLocal" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  "$DMG" >/dev/null

cp "$DMG" "$VERSIONED_DMG"

echo "DMG: $DMG"
echo "Versioned DMG: $VERSIONED_DMG"
