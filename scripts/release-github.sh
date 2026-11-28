#!/usr/bin/env bash
# Package + publish a GitHub Release for WowUp (bald-labs/Pactboard).
# Requires: GH_TOKEN or GITHUB_TOKEN with contents:write
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
: "${GH_TOKEN:=${GITHUB_TOKEN:-}}"
if [[ -z "${GH_TOKEN}" ]]; then
  echo "Set GH_TOKEN (or GITHUB_TOKEN) first."
  exit 1
fi
export GH_TOKEN
./scripts/package-pactboard.sh
VER="$(grep -E '^## Version:' Pactboard/Pactboard.toc | awk '{print $3}')"
TAG="v${VER}"
NOTES_FILE="$(mktemp)"
trap 'rm -f "$NOTES_FILE"' EXIT
{
  echo "## Pactboard ${VER}"
  echo
  echo "Install / update with WowUp → Install from URL → \`https://github.com/bald-labs/Pactboard\`"
  echo
  echo "Or extract the zip into \`Interface/AddOns\` and fully restart the client."
} > "$NOTES_FILE"

# Push branch if remote github exists
if git remote get-url github >/dev/null 2>&1; then
  git remote set-url github "https://x-access-token:${GH_TOKEN}@github.com/bald-labs/Pactboard.git"
  git push github HEAD:main || true
  git remote set-url github https://github.com/bald-labs/Pactboard.git
fi

if gh release view "$TAG" --repo bald-labs/Pactboard >/dev/null 2>&1; then
  gh release upload "$TAG" \
    "dist/Pactboard-${VER}.zip" \
    "dist/Pactboard-${VER}-forever.zip" \
    "dist/release.json" \
    --repo bald-labs/Pactboard --clobber
  echo "Updated assets on existing $TAG"
else
  gh release create "$TAG" \
    "dist/Pactboard-${VER}.zip" \
    "dist/Pactboard-${VER}-forever.zip" \
    "dist/release.json" \
    --repo bald-labs/Pactboard \
    --title "Pactboard ${VER}" \
    --notes-file "$NOTES_FILE"
  echo "Created $TAG"
fi
gh release view "$TAG" --repo bald-labs/Pactboard
