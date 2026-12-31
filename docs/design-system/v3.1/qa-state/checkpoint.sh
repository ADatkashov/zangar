#!/usr/bin/env bash
# Copies the runner scripts and click results from the session scratchpad into the repo.
# Usage: checkpoint.sh [run-dir]
set -euo pipefail
src="${1:-/tmp/claude-0/s/150774398508/scratchpad/full31}"
dst="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$dst/runner" "$dst/results"
cp "$src"/*.js "$src"/*.py "$src"/go.sh "$src"/vars.json "$dst/runner/"
for f in "$src"/results/*.jsonl; do
  [ -f "$f" ] && gzip -9nc "$f" > "$dst/results/$(basename "$f").gz"
done
