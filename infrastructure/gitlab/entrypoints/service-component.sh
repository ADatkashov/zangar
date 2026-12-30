#!/usr/bin/env bash
# Test and package one backend service. Usage: service-component.sh home-services
# Gradle services start PostgreSQL containers in their tests, so the job needs a container engine.
set -euo pipefail
cd "$(dirname "$0")/../../.."
name=${1:?service name}
[[ "$name" =~ ^[a-z-]+$ ]] && [ -d "services/$name" ] || { echo "unknown service: $name" >&2; exit 2; }
if [ -x "services/$name/gradlew" ]; then
  (cd "services/$name" && python3 ../../scripts/ci/retry_infra.py --attempts 3 --delay 15 -- ./gradlew --no-daemon test bootJar)
else
  sh "services/$name/build.sh"
  python3 scripts/smoke_service.py "$name" "services/$name/build/service.jar"
fi
