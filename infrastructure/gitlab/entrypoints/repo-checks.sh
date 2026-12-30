#!/usr/bin/env bash
# Repository-wide fast checks (architecture.yml: registry + impact). Usage: repo-checks.sh [BASE_SHA]
# Needs python3 with PyYAML, tree-sitter, tree-sitter-java and tree-sitter-dart, and full git history.
set -euo pipefail
cd "$(dirname "$0")/../../.."
base=${1:-}
# A branch's first pipeline reports an all-zero "before" SHA; compare with main instead of skipping.
[[ "$base" =~ ^0*$ ]] && base=$(git merge-base origin/main HEAD)
python3 -m unittest discover -s tests
python3 scripts/validate_registry.py
python3 scripts/hardcode_quality.py
python3 scripts/architecture_quality.py --base "$base"
python3 scripts/layering_quality.py
python3 -m scripts.complexity_quality --base "$base"
