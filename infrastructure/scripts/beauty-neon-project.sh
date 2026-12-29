#!/usr/bin/env bash
# Prints the id of the Neon project `zangar-beauty-dev`, and nothing else. A given id is accepted only if that project has this name,
# so the Beauty workflow can never run against another domain's database. Env: NEON_API_KEY, optional PROJECT_ID.
# Feature Flags DB passes PROJECT_NAME=zangar-platform-dev (ADR-024).
set -euo pipefail
name=${PROJECT_NAME:-zangar-beauty-dev}
api=${NEON_API_URL:-https://console.neon.tech/api/v2}
get() { curl -fsS -H "Authorization: Bearer ${NEON_API_KEY:?}" "$api/$1"; }
if [ -n "${PROJECT_ID:-}" ]; then
  [[ "$PROJECT_ID" =~ ^[a-z0-9-]{3,60}$ ]] || { echo "bad project id" >&2; exit 1; }
  actual=$(get "projects/$PROJECT_ID" | jq -r .project.name)
  [ "$actual" = "$name" ] || { echo "project $PROJECT_ID is '$actual', expected '$name'" >&2; exit 1; }
  echo "$PROJECT_ID"; exit 0
fi
ids() { jq -r --arg n "$name" '.projects[] | select(.name == $n) | .id'; }
# Personal API keys of organization accounts must name the organization; organization keys must not.
if list=$(get "projects?search=$name&limit=100" 2>/dev/null); then
  found=$(ids <<< "$list")
else
  found=""
  for org in $(get users/me/organizations | jq -r '.organizations[].id'); do
    list=$(get "projects?search=$name&limit=100&org_id=$org")
    found+="$(ids <<< "$list")"$'\n'
  done
fi
mapfile -t match < <(grep . <<< "$found" | sort -u)
[ "${#match[@]}" = 1 ] || { echo "expected exactly one Neon project '$name', found ${#match[@]} (apply Terraform first)" >&2; exit 1; }
echo "${match[0]}"
