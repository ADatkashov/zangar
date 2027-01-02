#!/usr/bin/env bash
# The cloud hosts' Prometheus config, derived from prometheus.yml: the services are scraped over TLS with the private
# CA, with a token Prometheus gets itself from Keycloak (client zangar-metrics), instead of the local credential files.
# Usage: cloud-config.sh <token URL> > prometheus.cloud.yml
set -euo pipefail
url=${1:-}
# Port 443 only: the monitoring host's security group lets no other public port out.
[[ $url =~ ^https://[A-Za-z0-9.-]+(:443)?/[A-Za-z0-9._/-]+$ ]] ||
  { echo "cloud-config: the token URL must be https on port 443" >&2; exit 1; }
awk -v url="$url" '
  $0 == "    authorization:" {
    getline # its credentials_file
    print "    oauth2:"
    print "      client_id: zangar-metrics"
    print "      client_secret_file: /run/credentials/metrics-client-secret"
    print "      token_url: " url
    print "    tls_config:"
    print "      ca_file: /run/credentials/app-ca.crt"
    print "      server_name: app.zangar.internal"
    next
  }
  { print }
' "$(dirname "$0")/prometheus.yml"
