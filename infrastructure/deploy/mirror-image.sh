#!/usr/bin/env bash
# Copies a signed release image into the registry in Kazakhstan without rebuilding it, keeping its digest.
# Usage: mirror-image.sh <source@sha256:digest> <destination repository>
# Env: COSIGN_IDENTITY_REGEXP (required: which workflow may have signed it), COSIGN_ISSUER.
# Prints the destination reference to deploy. Both registries must already be logged in.
set -euo pipefail
die() { echo "mirror-image: $*" >&2; exit 1; }
source_ref=${1:-} repository=${2:-}
[[ $source_ref =~ ^[a-z0-9./_:-]+@sha256:[0-9a-f]{64}$ ]] || die "source must be repository@sha256:<64 hex>"
[[ $repository =~ ^[a-z0-9./_:-]+$ ]] || die "invalid destination repository"
digest=${source_ref##*@}

cosign verify "$source_ref" --certificate-identity-regexp "${COSIGN_IDENTITY_REGEXP:?signer of the image}" \
  --certificate-oidc-issuer "${COSIGN_ISSUER:-https://token.actions.githubusercontent.com}" >/dev/null ||
  die "signature verification failed; nothing copied"

# The tag only keeps the registry from garbage-collecting the manifest; deployments use the digest.
docker buildx imagetools create --prefer-index=false -t "$repository:sha-${digest:7:12}" "$source_ref" >&2
docker buildx imagetools inspect "$repository@$digest" >/dev/null || die "the digest changed in the copy"
echo "$repository@$digest"
