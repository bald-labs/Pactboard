#!/usr/bin/env bash
# Zip Pactboard/ for CurseForge / manual install. Output: dist/Pactboard-<version>.zip
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="$(grep -E '^## Version:' "$ROOT/Pactboard/Pactboard.toc" | awk '{print $3}')"
OUT="$ROOT/dist"
mkdir -p "$OUT"
ZIP="$OUT/Pactboard-${VER}.zip"
rm -f "$ZIP"

# Keep license + changelog inside the addon folder for CF reviewers
cp -f "$ROOT/LICENSE" "$ROOT/Pactboard/LICENSE.txt"
cp -f "$ROOT/CHANGELOG.md" "$ROOT/Pactboard/CHANGELOG.md"
cp -f "$ROOT/README.md" "$ROOT/Pactboard/README.md"

(
  cd "$ROOT"
  zip -r "$ZIP" Pactboard \
    -x 'Pactboard/.DS_Store' \
    -x 'Pactboard/**/.DS_Store'
)
echo "Wrote $ZIP ($(du -h "$ZIP" | awk '{print $1}'))"
ls -la "$ZIP"
