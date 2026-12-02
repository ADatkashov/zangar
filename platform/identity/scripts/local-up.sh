#!/usr/bin/env bash
# Start the LOCAL identity stack and apply the declarative realm. Generates throwaway secrets into local/.env.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ ! -f local/.env ]; then
  umask 077
  { echo "KC_ADMIN_USER=kcadmin"; echo "KC_ADMIN_PASSWORD=$(openssl rand -hex 20)"; echo "KC_DB_PASSWORD=$(openssl rand -hex 20)"; } > local/.env
fi
grep -q '^KC_DB_SUPERUSER_PASSWORD=' local/.env || echo "KC_DB_SUPERUSER_PASSWORD=$(openssl rand -hex 20)" >> local/.env
grep -q '^ZANGAR_OTP_PEPPER=' local/.env || echo "ZANGAR_OTP_PEPPER=$(openssl rand -hex 24)" >> local/.env
# CI builds the image beforehand with a shared layer cache (IDENTITY_IMAGE_PREBUILT=1); local runs build here.
if [ "${IDENTITY_IMAGE_PREBUILT:-}" = 1 ]; then BUILD_FLAG=--no-build; else BUILD_FLAG=--build; fi
docker compose -f local/compose.yml --env-file local/.env up -d $BUILD_FLAG
for i in $(seq 1 90); do
  curl -fsS http://127.0.0.1:8180/health/ready >/dev/null 2>&1 && break
  sleep 2
done
curl -fsS http://127.0.0.1:8180/health/ready >/dev/null
set -a; . local/.env; set +a
KC_URL=http://localhost:8180 python3 scripts/kc_realm.py apply --env local
echo "Keycloak ready: http://localhost:8180/realms/zangar-local (admin credentials in local/.env)"
