#!/usr/bin/env bash
# Full-history gitleaks, same pinned binary as .github/workflows/secret-scan.yml (a test keeps them equal).
set -euo pipefail
cd "$(dirname "$0")/../../.."
version=8.21.2
sha=5bc41815076e6ed6ef8fbecc9d9b75bcae31f39029ceb55da08086315316e3ba
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
curl -fsSL --retry 3 --retry-all-errors -o "$dir/gitleaks.tar.gz" \
  "https://github.com/gitleaks/gitleaks/releases/download/v$version/gitleaks_${version}_linux_x64.tar.gz"
echo "$sha  $dir/gitleaks.tar.gz" | sha256sum -c -
tar xzf "$dir/gitleaks.tar.gz" -C "$dir" gitleaks
"$dir/gitleaks" detect --source . --redact --no-banner
