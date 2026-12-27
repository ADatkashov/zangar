#!/usr/bin/env bash
# Prints .github/dev.env as KEY=VALUE lines for $GITHUB_ENV; a non-empty variable of the same name wins.
set -euo pipefail
while IFS='=' read -r key value; do
  [[ "$key" =~ ^[A-Z_]+$ ]] || continue
  printf '%s=%s\n' "$key" "${!key:-$value}"
done < "$(dirname "$0")/dev.env"
