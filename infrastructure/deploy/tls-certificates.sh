#!/usr/bin/env bash
# Creates the private CA and the hosts' server certificate of one environment, on the operator's machine.
# Usage: tls-certificates.sh <new directory> [days of the host certificate, default 397]
# Store ca.key offline. Put into Lockbox: TLS_CERT_B64 and TLS_KEY_B64 (secret zangar-<env>-tls) from
# `base64 -w0 host.crt` / `host.key`; TLS_CA_B64 (that secret and zangar-<env>-monitoring) from ca.crt; OTLP_TLS_CERT_B64
# and OTLP_TLS_KEY_B64 (zangar-<env>-monitoring) from otlp.crt / otlp.key. Then delete host.key and otlp.key.
set -euo pipefail

dir=${1:?new directory} days=${2:-397}
name=app.zangar.internal
[[ ! -e $dir ]] || { echo "tls-certificates: $dir exists; keys are never overwritten" >&2; exit 1; }
umask 077
mkdir -p "$dir"
cd "$dir"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 3650 -subj "/CN=ZANGAR internal CA" \
  -addext "basicConstraints=critical,CA:TRUE,pathlen:0" -addext "keyUsage=critical,keyCertSign" \
  -keyout ca.key -out ca.crt 2>/dev/null
issue() { # file name, DNS name
  openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=$2" -keyout "$1.key" -out "$1.csr" \
    2>/dev/null
  printf 'subjectAltName=DNS:%s\nextendedKeyUsage=serverAuth\nbasicConstraints=CA:FALSE\n' "$2" >ext.cnf
  openssl x509 -req -in "$1.csr" -CA ca.crt -CAkey ca.key -CAcreateserial -days "$days" -extfile ext.cnf \
    -out "$1.crt" 2>/dev/null
  rm -f "$1.csr" ext.cnf ca.srl
}
issue host "$name"
issue otlp monitoring.zangar.internal # the collector on the monitoring host
echo "tls-certificates: wrote $dir (host certificate expires $(openssl x509 -in host.crt -noout -enddate | cut -d= -f2))"
