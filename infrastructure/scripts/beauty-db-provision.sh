#!/usr/bin/env bash
# Beauty DB provisioning. Secrets only via environment; never printed or written to disk by this script.
#   ADMIN_URL   connection as the migration owner (beauty_migrator), required
#   APP_ROLE    default beauty_app      DB_NAME default zangar_beauty
# Also used by Feature Flags DB (platform_db), which sets:
#   OPS_DIR          directory with that service's runtime-grants.sql and check-runtime-grants.sql (default: Beauty's)
#   HISTORY_TABLE    Flyway history `grants` reads (default flyway_schema_history); Platform Core DB: the one in `core`
#   MIN_MIGRATIONS   successful Flyway history rows `grants` requires (default 2)
# Order (enforced by the workflow, and re-checked by `grants`): role -> Flyway as migrator -> grants -> rotate -> check-grants.
#   role     create/repair the runtime role (NOLOGIN, no table privileges)
#   grants   refuses unless the Flyway history shows applied migrations; then applies the service's runtime-grants.sql
#   rotate   new random password + LOGIN; the password is delivered ONLY to PASSWORD_SINK_CMD's stdin (never argv/stdout/log)
#   lockdown NOLOGIN + password removed
#   require-active / require-inactive guard upgrade and bootstrap paths
#   check-grants reads effective privileges of an existing login-enabled role
set -euo pipefail
mode=${1:?usage: beauty-db-provision.sh role|grants|rotate|lockdown|require-active|require-inactive|check-grants}
: "${ADMIN_URL:?}"
app=${APP_ROLE:-beauty_app}; db=${DB_NAME:-zangar_beauty}
[[ "$app" =~ ^[a-z][a-z0-9_]{2,40}$ ]] || { echo "bad APP_ROLE" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
ops=${OPS_DIR:-$here/../../services/beauty/src/main/resources/ops}
min=${MIN_MIGRATIONS:-2}
[[ "$min" =~ ^[1-9][0-9]?$ ]] || { echo "bad MIN_MIGRATIONS" >&2; exit 2; }
history=${HISTORY_TABLE:-flyway_schema_history}
[[ "$history" =~ ^([a-z][a-z0-9_]*\.)?[a-z][a-z0-9_]*$ ]] || { echo "bad HISTORY_TABLE" >&2; exit 2; }
q() { psql "$ADMIN_URL" -X -q -v ON_ERROR_STOP=1 "$@"; }
case $mode in
  require-active|require-inactive)
    login=$(q -At -c "SELECT rolcanlogin FROM pg_roles WHERE rolname = '$app'")
    if [[ $mode == require-active && $login != t ]]; then
      echo "migration requires an existing login-enabled runtime role; first run uses mode=rotate" >&2; exit 1
    fi
    if [[ $mode == require-inactive && $login == t ]]; then
      echo "bootstrap verification would replace active runtime credentials; select migrate" >&2; exit 1
    fi ;;
  check-grants) q -v runtime_role="$app" -f "$ops/check-runtime-grants.sql" ;;
  role) q -v app="$app" -v dbname="$db" -f "$here/beauty-bootstrap-role.sql" ;;
  grants)
    n=$(q -At -c "SELECT count(*) FROM $history WHERE success" 2>/dev/null || echo 0)
    [ "${n:-0}" -ge "$min" ] || { echo "refusing grants: migrations have not run (successful history rows: ${n:-0})" >&2; exit 1; }
    q -1 -v runtime_role="$app" -f "$ops/runtime-grants.sql" ;;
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
echo "beauty-db-provision $mode OK (role=$app db=$db)"
