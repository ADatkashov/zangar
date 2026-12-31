#!/usr/bin/env bash
# Encrypted GitLab backup: application data and /etc/gitlab (without gitlab-secrets.json a backup cannot be
# restored). Only the age PUBLIC key is on the server; the private key stays with the owner, offline.
# Env: AGE_RECIPIENT (required), OUT_DIR, BACKUP_S3_URI + BACKUP_S3_ENDPOINT (optional upload with rclone).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
: "${AGE_RECIPIENT:?public key that the backup is encrypted to}"
out=${OUT_DIR:-/srv/gitlab/encrypted-backups} # data disk, not the boot disk
keep=${KEEP_LOCAL:-3}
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
  # rclone sends Content-MD5 with every object and part; a bucket with a default object lock rejects uploads
  # without it (the AWS CLI does not send it). Keys: AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY.
  export RCLONE_CONFIG=/dev/null RCLONE_CONFIG_BACKUP_TYPE=s3 RCLONE_CONFIG_BACKUP_PROVIDER=Other \
    RCLONE_CONFIG_BACKUP_ENV_AUTH=true RCLONE_CONFIG_BACKUP_REGION="${BACKUP_S3_REGION:-kz1}" \
    RCLONE_CONFIG_BACKUP_ENDPOINT="${BACKUP_S3_ENDPOINT:?}"
  target=${BACKUP_S3_URI#s3://}
  for file in "$out/$stamp"-*.age "$out/$stamp.sha256"; do
    rclone copyto --s3-no-check-bucket --s3-no-head "$file" "backup:${target%/}/${file##*/}"
  done
fi
# Keep the newest sets locally. Reached only when the upload (if configured) succeeded.
ls -1 "$out"/*.sha256 | sort -r | tail -n +$((keep + 1)) | while read -r old; do
  old=${old%.sha256}
  rm -f "$old.sha256" "$old-data.tar.age" "$old-config.tar.age"
done
echo "backup: $out/$stamp"
