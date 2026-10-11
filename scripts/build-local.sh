#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "LayaLocal requires Apple Silicon (arm64)." >&2
  exit 1
fi

command -v uv >/dev/null || { echo "uv is required"; exit 1; }
command -v swift >/dev/null || { echo "Swift is required"; exit 1; }

if [[ ! -f "Resources/AppIcon.icns" ]]; then
  swift scripts/make-icon.swift
fi

APP_VERSION="${LAYA_APP_VERSION:-0.1.0}"
BUILD_NUMBER="${LAYA_BUILD_NUMBER:-$(date +%Y%m%d%H%M)}"

if [[ ! -x "sidecar/.venv/bin/python" ]]; then
  uv venv --python 3.12 sidecar/.venv
fi

uv pip install \
  --python sidecar/.venv/bin/python \
  -r sidecar/requirements.txt \
  pyinstaller

(
  cd sidecar
  "$ROOT/sidecar/.venv/bin/pyinstaller" --clean --noconfirm laya_sidecar.spec
)

swift build -c release --arch arm64
"$ROOT/scripts/assemble-app.sh" "$APP_VERSION" "$BUILD_NUMBER"
LAYA_APP_VERSION="$APP_VERSION" "$ROOT/scripts/create-dmg.sh"

echo "Built: $ROOT/build/LayaLocal.dmg"
