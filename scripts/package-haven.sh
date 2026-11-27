#!/usr/bin/env bash
# Zip Haven/ for CurseForge / manual install. Output: dist/Haven-<version>.zip
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="$(grep -E '^## Version:' "$ROOT/Haven/Haven.toc" | awk '{print $3}')"
OUT="$ROOT/dist"
mkdir -p "$OUT"
ZIP="$OUT/Haven-${VER}.zip"
rm -f "$ZIP"
(
  cd "$ROOT"
  zip -r "$ZIP" Haven \
    -x 'Haven/.DS_Store' \
    -x 'Haven/**/.DS_Store'
)
echo "Wrote $ZIP"
ls -la "$ZIP"
