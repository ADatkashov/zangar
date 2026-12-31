#!/usr/bin/env bash
# TLS in front of this host's services: the load balancer and the monitoring host reach them only through it, on
# the service's host port + 1000. Run at boot, and again after the certificate in Lockbox changed.
# Usage: tls-proxy.sh <service>...     Reads TLS_CERT_B64 and TLS_KEY_B64 from <env dir>/tls.env (fetch-secrets.sh).
set -euo pipefail
die() { echo "tls-proxy: $*" >&2; exit 1; }

here=$(cd "$(dirname "$0")" && pwd)
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}
dir=$env_dir/tls
uid=${ZANGAR_PROXY_UID:-101} # the user of the unprivileged nginx image
(($#)) || die "usage: tls-proxy.sh <service>..."

entry() { sed -n "s/^$1='\(.*\)'$/\1/p" "$env_dir/tls.env"; }
cert=$(entry TLS_CERT_B64) key=$(entry TLS_KEY_B64)
[[ -n $cert && -n $key ]] || die "tls.env needs TLS_CERT_B64 and TLS_KEY_B64 (tls-certificates.sh)"

mkdir -p "$dir"
for pair in "cert.pem:$cert" "key.pem:$key"; do
  base64 -d <<<"${pair#*:}" | install -m 0400 -o "$uid" -g "${ZANGAR_PROXY_GID:-$uid}" /dev/stdin "$dir/${pair%%:*}" ||
    die "cannot write ${pair%%:*}"
done

servers="" ports=()
for service in "$@"; do
  [[ $service =~ ^[a-z][a-z0-9-]*$ ]] || die "invalid service name"
  read -r _ port _ < <(grep -E "^${service}[[:space:]]" "$here/services.conf") || die "unknown service: $service"
  ports+=("$((port + 1000))")
  # TCP level: HTTP headers from the load balancer and websockets pass through unchanged.
  servers+="  server { listen $((port + 1000)) ssl; proxy_pass host.docker.internal:$port; proxy_timeout 1h; }"$'\n'
done

cat >"$dir/nginx.conf" <<CONF
worker_processes auto;
pid /tmp/nginx.pid;
events { worker_connections 4096; }
stream {
  ssl_certificate /etc/nginx/tls/cert.pem;
  ssl_certificate_key /etc/nginx/tls/key.pem;
  ssl_protocols TLSv1.2 TLSv1.3;
$servers}
CONF
chmod 0644 "$dir/nginx.conf"

{
  cat <<YAML
services:
  proxy:
    image: nginxinc/nginx-unprivileged:1.28-alpine
    restart: unless-stopped
    volumes:
      - $dir/nginx.conf:/etc/nginx/nginx.conf:ro
      - $dir/cert.pem:/etc/nginx/tls/cert.pem:ro
      - $dir/key.pem:/etc/nginx/tls/key.pem:ro
    extra_hosts: ["host.docker.internal:host-gateway"]
    mem_limit: 128m
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    logging:
      driver: json-file
      options: {max-size: "20m", max-file: "5"}
    ports:
YAML
  for port in "${ports[@]}"; do echo "      - \"$port:$port\""; done
} >"$dir/compose.yaml"
docker compose -p zangar-tls -f "$dir/compose.yaml" up -d --force-recreate
