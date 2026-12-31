#!/usr/bin/env bash
# Creates the private CA and the hosts' server certificate of one environment, on the operator's machine.
# Usage: tls-certificates.sh <new directory> [days of the host certificate, default 397]
# Store ca.key offline. Put into Lockbox: TLS_CERT_B64 and TLS_KEY_B64 (secret zangar-<env>-tls) from
# `base64 -w0 host.crt` / `host.key`, and TLS_CA_B64 (secret zangar-<env>-monitoring) from ca.crt. Then delete host.key.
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
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=$name" -keyout host.key -out host.csr \
  2>/dev/null
printf 'subjectAltName=DNS:%s\nextendedKeyUsage=serverAuth\nbasicConstraints=CA:FALSE\n' "$name" >ext.cnf
openssl x509 -req -in host.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days "$days" -extfile ext.cnf \
  -out host.crt 2>/dev/null
rm -f host.csr ext.cnf ca.srl
echo "tls-certificates: wrote $dir (host certificate expires $(openssl x509 -in host.crt -noout -enddate | cut -d= -f2))"
