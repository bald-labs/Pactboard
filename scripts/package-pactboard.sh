#!/usr/bin/env bash
# Zip Pactboard/ for CurseForge / WowUp / manual install.
# Outputs:
#   dist/Pactboard-<ver>.zip
#   dist/Pactboard-<ver>-forever.zip   (same payload; WowUp Forever looks for -forever)
#   dist/release.json                  (WowUp / Wago flavor map)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="$(grep -E '^## Version:' "$ROOT/Pactboard/Pactboard.toc" | awk '{print $3}')"
IFACE="$(grep -E '^## Interface:' "$ROOT/Pactboard/Pactboard.toc" | awk '{print $3}')"
OUT="$ROOT/dist"
mkdir -p "$OUT"
ZIP="$OUT/Pactboard-${VER}.zip"
ZIP_FOREVER="$OUT/Pactboard-${VER}-forever.zip"
JSON="$OUT/release.json"
rm -f "$ZIP" "$ZIP_FOREVER" "$JSON"

# Keep license + changelog inside the addon folder for CF reviewers
cp -f "$ROOT/LICENSE" "$ROOT/Pactboard/LICENSE.txt"
cp -f "$ROOT/CHANGELOG.md" "$ROOT/Pactboard/CHANGELOG.md"
cp -f "$ROOT/README.md" "$ROOT/Pactboard/README.md"

# Ship the Discord bridge inside the addon so running it from
# Interface/AddOns/Pactboard/companion writes InviteDrop next to the TOC.
rm -rf "$ROOT/Pactboard/companion"
mkdir -p "$ROOT/Pactboard/companion"
cp -f "$ROOT/companion/pactboard-bridge.mjs" "$ROOT/Pactboard/companion/"
cp -f "$ROOT/companion/bot-commands.mjs" "$ROOT/Pactboard/companion/"
cp -f "$ROOT/companion/roster-format.mjs" "$ROOT/Pactboard/companion/"
cp -f "$ROOT/companion/setup-wowdir.mjs" "$ROOT/Pactboard/companion/"
cp -f "$ROOT/companion/config.example.json" "$ROOT/Pactboard/companion/"
cp -f "$ROOT/companion/README.md" "$ROOT/Pactboard/companion/"
# Never ship secrets
rm -f "$ROOT/Pactboard/companion/config.json" "$ROOT/Pactboard/companion/state.json"

(
  cd "$ROOT"
  zip -qr "$ZIP" Pactboard \
    -x 'Pactboard/.DS_Store' \
    -x 'Pactboard/**/.DS_Store' \
    -x 'Pactboard/companion/config.json' \
    -x 'Pactboard/companion/state.json'
)
cp -f "$ZIP" "$ZIP_FOREVER"

# WowUp Forever uses release.json when present on the GitHub Release
cat > "$JSON" <<EOF
{
  "releases": [
    {
      "name": "Pactboard",
      "version": "v${VER}",
      "filename": "Pactboard-${VER}-forever.zip",
      "nolib": false,
      "metadata": [
        { "flavor": "forever", "interface": ${IFACE} }
      ]
    },
    {
      "name": "Pactboard",
      "version": "v${VER}",
      "filename": "Pactboard-${VER}.zip",
      "nolib": false,
      "metadata": [
        { "flavor": "forever", "interface": ${IFACE} }
      ]
    }
  ]
}
EOF

echo "Wrote $ZIP ($(du -h "$ZIP" | awk '{print $1}'))"
echo "Wrote $ZIP_FOREVER"
echo "Wrote $JSON"
ls -la "$ZIP" "$ZIP_FOREVER" "$JSON"
