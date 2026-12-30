#!/usr/bin/env bash
# Encrypted GitLab backup: application data and /etc/gitlab (without gitlab-secrets.json a backup cannot be
# restored). Only the age PUBLIC key is on the server; the private key stays with the owner, offline.
# Env: AGE_RECIPIENT (required), OUT_DIR, BACKUP_S3_URI + BACKUP_S3_ENDPOINT (optional upload with the aws CLI).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
: "${AGE_RECIPIENT:?public key that the backup is encrypted to}"
out=${OUT_DIR:-/srv/gitlab-backups}
compose=(docker compose -f "$here/compose.yaml")
stamp=$(date -u +%Y%m%dT%H%M%SZ)
umask 077
mkdir -p "$out"

"${compose[@]}" exec -T gitlab gitlab-backup create BACKUP="$stamp" CRON=1
archive=/var/opt/gitlab/backups/${stamp}_gitlab_backup.tar
"${compose[@]}" exec -T gitlab cat "$archive" | age -r "$AGE_RECIPIENT" -o "$out/$stamp-data.tar.age"
"${compose[@]}" exec -T gitlab tar -C /etc/gitlab -cf - . | age -r "$AGE_RECIPIENT" -o "$out/$stamp-config.tar.age"
"${compose[@]}" exec -T gitlab rm -f "$archive"
(cd "$out" && sha256sum "$stamp"-*.age >"$stamp.sha256")

if [[ -n ${BACKUP_S3_URI:-} ]]; then
  for file in "$out/$stamp"-*.age "$out/$stamp.sha256"; do
    aws --endpoint-url "${BACKUP_S3_ENDPOINT:?}" s3 cp --only-show-errors "$file" "$BACKUP_S3_URI/"
  done
fi
echo "backup: $out/$stamp"
