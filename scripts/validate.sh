#!/usr/bin/env bash
# Local / Cloud Agent hello-world: syntax-check Lua + companion, then package a release zip.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "== Pactboard validate =="
command -v luac >/dev/null || { echo "luac missing"; exit 1; }
command -v zip >/dev/null || { echo "zip missing"; exit 1; }
command -v node >/dev/null || { echo "node missing"; exit 1; }

shopt -s nullglob
files=(Pactboard/*.lua)
if [[ ${#files[@]} -eq 0 ]]; then
  echo "No Pactboard/*.lua found"
  exit 1
fi
for f in "${files[@]}"; do
  luac -p "$f"
done
echo "Lua OK (${#files[@]} files)"

node --check companion/pactboard-bridge.mjs
node --check companion/bot-commands.mjs
node companion/bot-commands.test.mjs
node companion/roster-format.test.mjs
lua scripts/stress-altinvite.lua
echo "Companion OK"

./scripts/package-pactboard.sh
echo "Validate complete"
