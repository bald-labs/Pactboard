#!/usr/bin/env bash
# Zip Pactboard/ for CurseForge / manual install. Output: dist/Pactboard-<version>.zip
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="$(grep -E '^## Version:' "$ROOT/Pactboard/Pactboard.toc" | awk '{print $3}')"
OUT="$ROOT/dist"
mkdir -p "$OUT"
ZIP="$OUT/Pactboard-${VER}.zip"
rm -f "$ZIP"
(
  cd "$ROOT"
  zip -r "$ZIP" Pactboard \
    -x 'Pactboard/.DS_Store' \
    -x 'Pactboard/**/.DS_Store'
)
echo "Wrote $ZIP"
ls -la "$ZIP"
