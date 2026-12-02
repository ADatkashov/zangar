#!/usr/bin/env bash
# Provision/verify/rotate the Keycloak runtime DB role. Secrets only via environment; never printed or written to disk.
#   ADMIN_URL   privileged provisioning connection (required)
#   APP_ROLE    default keycloak_app      DB_NAME default keycloak     DB_SCHEMA default keycloak
# Modes:
#   provision  create/repair the role and grants (role stays NOLOGIN when it has no password yet)
#   rotate     provision + new random password + LOGIN; the password is written ONLY to the file in PASSWORD_SINK_CMD's stdin
#              (PASSWORD_SINK_CMD reads the password from stdin, e.g. a Render env-var updater). Refuses without a sink.
#   lockdown   NOLOGIN + password removed
set -euo pipefail
mode=${1:?usage: db-provision.sh provision|rotate|lockdown}
: "${ADMIN_URL:?}"
app=${APP_ROLE:-keycloak_app}; db=${DB_NAME:-keycloak}; schema=${DB_SCHEMA:-keycloak}
here=$(cd "$(dirname "$0")" && pwd)
q() { psql "$ADMIN_URL" -X -q -v ON_ERROR_STOP=1 -v app="$app" -v dbname="$db" -v schema="$schema" "$@"; }
case $mode in
  provision) q -f "$here/../db/bootstrap.sql" ;;
  lockdown)  q -c "ALTER ROLE \"$app\" NOLOGIN PASSWORD NULL" ;;
  rotate)
    : "${PASSWORD_SINK_CMD:?rotate needs a sink so the new password is never lost or logged}"
    q -f "$here/../db/bootstrap.sql"
    pw=$(openssl rand -base64 36 | tr -d '/+=\n' | cut -c1-40)
    [ "${#pw}" -ge 32 ] || { echo "password generation failed" >&2; exit 1; }
    # Deliver first, then activate: a failing sink leaves the old password in place.
    printf '%s' "$pw" | bash -c "$PASSWORD_SINK_CMD"
    # stdin (not -c): psql interpolates :'pw' only for stdin/-f input, and the statement never reaches argv.
    PGAPP_PW=$pw q -v pwrole="$app" <<'SQL'
\getenv pw PGAPP_PW
SELECT format('ALTER ROLE %I LOGIN PASSWORD %L', :'pwrole', :'pw') \gexec
SQL
    unset pw ;;
  *) echo "unknown mode $mode" >&2; exit 2 ;;
esac
echo "db-provision $mode OK (role=$app db=$db schema=$schema)"
