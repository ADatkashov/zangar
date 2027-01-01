#!/usr/bin/env bash
# Puts the OpenTelemetry Java agent and the CA of the collector's certificate on an app host; deploy.sh then starts
# the Java services with it (compose.telemetry.yaml). Reads TLS_CA_B64 from <env dir>/tls.env (fetch-secrets.sh).
# Failure is not fatal: services run without telemetry.
set -euo pipefail
die() { echo "otel-agent: $*" >&2; exit 1; }

here=$(cd "$(dirname "$0")" && pwd)
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}
dir=${ZANGAR_OTEL_DIR:-/var/lib/zangar/otel} # readable by the containers' user
version=2.34.0
sha256=${ZANGAR_OTEL_AGENT_SHA256:-da44154cea128257779c8a782b9651fd7c0c6aa177cd3810f9a867ac8509555d}
url=${ZANGAR_OTEL_AGENT_URL:-https://repo1.maven.org/maven2/io/opentelemetry/javaagent/opentelemetry-javaagent/$version/opentelemetry-javaagent-$version.jar}

ca=$(sed -n "s/^TLS_CA_B64='\(.*\)'$/\1/p" "$env_dir/tls.env" 2>/dev/null || true)
[[ -n $ca ]] || die "tls.env has no TLS_CA_B64; telemetry stays off"
mkdir -p "$dir"
chmod 0755 "$dir"
rm -f "$dir/ca.crt.new" # `install /dev/stdin <existing file>` fails with uutils coreutils (Ubuntu 26.04)
base64 -d <<<"$ca" | install -m 0644 /dev/stdin "$dir/ca.crt.new"
mv -f "$dir/ca.crt.new" "$dir/ca.crt"
install -m 0644 "$here/java-agent.properties" "$dir/java-agent.properties"

checksum() { [[ -f $1 ]] && [[ $(sha256sum "$1" | cut -d' ' -f1) == "$sha256" ]]; }
if ! checksum "$dir/agent.jar"; then
  tmp=$(mktemp "$dir/.agent.XXXXXX")
  trap 'rm -f "$tmp"' EXIT
  # Bounded: services wait for this at boot.
  curl -fsSL --retry 3 --retry-delay "${ZANGAR_RETRY_DELAY:-10}" --retry-max-time 60 --connect-timeout 10 -m 60 -o "$tmp" "$url" || die "cannot download the agent"
  checksum "$tmp" || die "the downloaded agent does not have the pinned SHA-256"
  chmod 0644 "$tmp"
  mv "$tmp" "$dir/agent.jar"
fi
echo "otel-agent: agent $version is ready"
