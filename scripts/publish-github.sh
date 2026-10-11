#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

: "${GH_TOKEN:?Set GH_TOKEN to a GitHub token with repo scope.}"
REPO="${LAYALOCAL_REPO:-m0ba/laya-local-app}"
API="https://api.github.com"

repo_status="$(
  curl -sS -o /dev/null -w '%{http_code}' \
    -H "Authorization: Bearer $GH_TOKEN" \
    -H "Accept: application/vnd.github+json" \
    "$API/repos/$REPO"
)"

if [[ "$repo_status" == "404" ]]; then
  owner="${REPO%%/*}"
  name="${REPO##*/}"
  login="$(
    curl -fsS \
      -H "Authorization: Bearer $GH_TOKEN" \
      -H "Accept: application/vnd.github+json" \
      "$API/user" | python3 -c 'import json,sys; print(json.load(sys.stdin)["login"])'
  )"
  if [[ "$owner" == "$login" ]]; then
    payload="{\"name\":\"$name\",\"private\":true}"
    endpoint="$API/user/repos"
  else
    payload="{\"name\":\"$name\",\"private\":true}"
    endpoint="$API/orgs/$owner/repos"
  fi
  curl -fsS \
    -X POST \
    -H "Authorization: Bearer $GH_TOKEN" \
    -H "Accept: application/vnd.github+json" \
    -d "$payload" \
    "$endpoint" >/dev/null
elif [[ "$repo_status" != "200" ]]; then
  echo "GitHub API returned HTTP $repo_status for $REPO" >&2
  exit 1
fi

if [[ ! -d .git ]]; then
  git init -b main
fi

git config user.name "m0ba"
git config user.email "m0ba@users.noreply.github.com"
git add -A
if ! git diff --cached --quiet; then
  git commit -m "Build Laya Local macOS app"
fi

if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "https://github.com/$REPO.git"
else
  git remote add origin "https://github.com/$REPO.git"
fi

# The token stays in the environment. It is not written to git config or logs.
git -c credential.helper='!f(){ echo username=x-access-token; echo password="$GH_TOKEN"; }; f' \
  push -u origin main

echo "Pushed: https://github.com/$REPO"
