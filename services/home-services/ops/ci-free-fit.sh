#!/usr/bin/env bash
# MEASURES whether the service fits Render Free (512 MB RAM, 0.1 CPU) by running the exact image with those limits. Never changes any plan.
# Prints one HS_FREE_FIT {json} line. Exit 0 = fits and became ready within the 15 minute deploy window, 1 = does not fit (a blocker to record).
set -uo pipefail
img=${1:?image}
net=zhs-fit; pg=zhs-fit-pg; app=zhs-fit-app
docker network create $net >/dev/null
trap 'docker rm -f $pg $app >/dev/null 2>&1 || true; docker network rm $net >/dev/null 2>&1 || true' EXIT
pw=$(openssl rand -hex 16); echo "::add-mask::$pw"
docker run -d --name $pg --network $net -e POSTGRES_PASSWORD="$pw" -e POSTGRES_DB=hs postgres:16 >/dev/null
for i in $(seq 1 40); do docker exec $pg pg_isready -U postgres -d hs >/dev/null 2>&1 && break; sleep 1; done; sleep 2
url=jdbc:postgresql://$pg:5432/hs
docker run --rm --network $net -e SPRING_PROFILES_ACTIVE=migrate -e DB_URL="$url" -e MIGRATION_USER=postgres -e MIGRATION_PASSWORD="$pw" "$img" >/dev/null 2>&1
t0=$(date +%s)
docker run -d --name $app --network $net --memory=512m --memory-swap=512m --cpus=0.1 -p 127.0.0.1::8080 \
  -e DB_URL="$url" -e DB_USER=postgres -e DB_PASSWORD="$pw" -e OIDC_AUDIENCE=zangar-api -e OIDC_ISSUER=https://issuer.test \
  -e OIDC_JWK_SET_URI=http://localhost:9/jwks "$img" >/dev/null
port=$(docker port $app 8080/tcp | head -1 | cut -d: -f2)
ready=-1
for i in $(seq 1 450); do   # 450 x 2 s = 15 min
  [ "$(docker inspect $app --format '{{.State.Running}}')" = true ] || break
  if curl -fsS -m 5 "http://127.0.0.1:$port/actuator/health/readiness" >/dev/null 2>&1; then ready=$(( $(date +%s) - t0 )); break; fi
  sleep 2
done
oom=$(docker inspect $app --format '{{.State.OOMKilled}}')
mem=$(docker stats --no-stream --format '{{.MemUsage}}' $app 2>/dev/null | cut -d/ -f1 | tr -d ' ')
for i in 1 2 3 4 5; do curl -s -o /dev/null -m 20 "http://127.0.0.1:$port/api/v1/services"; done
mem2=$(docker stats --no-stream --format '{{.MemUsage}}' $app 2>/dev/null | cut -d/ -f1 | tr -d ' ')
fits=false; [ "$ready" -ge 0 ] && [ "$oom" = false ] && fits=true
echo "HS_FREE_FIT {\"limits\":\"512MiB,0.1cpu\",\"ready_seconds\":$ready,\"oom_killed\":$oom,\"mem_after_ready\":\"${mem:-n/a}\",\"mem_after_requests\":\"${mem2:-n/a}\",\"fits\":$fits}"
[ "$fits" = true ]
