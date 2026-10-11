#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

: "${GH_TOKEN:?Set GH_TOKEN to a GitHub token with repo and workflow scope.}"
VERSION="${1:-}"
[[ -n "$VERSION" ]] || { echo "Usage: GH_TOKEN=... ./scripts/release-github.sh 1.0.0" >&2; exit 1; }

TAG="v${VERSION#v}"
REPO="${LAYALOCAL_REPO:-m0ba/laya-local-app}"

if git rev-parse "$TAG" >/dev/null 2>&1; then
  echo "Tag already exists: $TAG" >&2
  exit 1
fi

git tag -a "$TAG" -m "Laya Local $VERSION"

if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "https://github.com/$REPO.git"
else
  git remote add origin "https://github.com/$REPO.git"
fi

git -c credential.helper='!f(){ echo username=x-access-token; echo password="$GH_TOKEN"; }; f' \
  push origin "$TAG"

echo "Release workflow triggered: https://github.com/$REPO/actions"
