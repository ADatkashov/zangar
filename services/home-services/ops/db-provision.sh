#!/usr/bin/env bash
# Home Services DB provisioning. Secrets only via environment; never printed or written to disk by this script.
#   ADMIN_URL   connection as the migration owner (home_services_migrator), required
#   APP_ROLE    default home_services_app      DB_NAME default zangar_home_services
# Order (enforced by the workflow, and re-checked by `grants`): role -> Flyway as migrator -> grants -> verify.
#   role     create/repair the runtime role (NOLOGIN, no table privileges)
#   grants   refuses unless the Flyway history shows applied migrations; then applies runtime-grants.sql
#   rotate   new random password + LOGIN; the password is delivered ONLY to PASSWORD_SINK_CMD's stdin (never argv/stdout/log)
#   lockdown NOLOGIN + password removed
set -euo pipefail
mode=${1:?usage: db-provision.sh role|grants|rotate|lockdown}
: "${ADMIN_URL:?}"
app=${APP_ROLE:-home_services_app}; db=${DB_NAME:-zangar_home_services}
[[ "$app" =~ ^[a-z][a-z0-9_]{2,40}$ ]] || { echo "bad APP_ROLE" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
q() { psql "$ADMIN_URL" -X -q -v ON_ERROR_STOP=1 "$@"; }
case $mode in
  role) q -v app="$app" -v dbname="$db" -f "$here/bootstrap-role.sql" ;;
  grants)
    n=$(q -At -c "SELECT count(*) FROM flyway_schema_history WHERE success" 2>/dev/null || echo 0)
    [ "${n:-0}" -ge 2 ] || { echo "refusing grants: migrations have not run (successful history rows: ${n:-0})" >&2; exit 1; }
    q -v runtime_role="$app" -f "$here/../src/main/resources/ops/runtime-grants.sql" ;;
  lockdown) q -c "ALTER ROLE \"$app\" NOLOGIN PASSWORD NULL" ;;
  rotate)
    : "${PASSWORD_SINK_CMD:?rotate needs a sink so the new password is never lost or logged}"
    pw=$(openssl rand -base64 36 | tr -d '/+=\n' | cut -c1-40)
    [ "${#pw}" -ge 32 ] || { echo "password generation failed" >&2; exit 1; }
    # Deliver first, then activate: a failing sink leaves the old password in place.
    printf '%s' "$pw" | bash -c "$PASSWORD_SINK_CMD"
    PGAPP_PW=$pw q -v pwrole="$app" <<'SQL'
\getenv pw PGAPP_PW
SELECT format('ALTER ROLE %I LOGIN PASSWORD %L', :'pwrole', :'pw') \gexec
SQL
    unset pw ;;
  *) echo "unknown mode $mode" >&2; exit 2 ;;
esac
echo "db-provision $mode OK (role=$app db=$db)"
