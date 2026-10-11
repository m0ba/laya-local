#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/LayaLocal.app"
DMG="$ROOT/build/LayaLocal.dmg"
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

echo "DMG: $DMG"
