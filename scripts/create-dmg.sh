#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/LayaLocal.app"
DMG="$ROOT/build/LayaLocal.dmg"

python3 - "$DMG" <<'PY'
import os
import sys
try:
    os.unlink(sys.argv[1])
except FileNotFoundError:
    pass
PY

hdiutil create \
  -volname "LayaLocal" \
  -srcfolder "$APP" \
  -ov \
  -format UDZO \
  "$DMG" >/dev/null

echo "DMG: $DMG"
