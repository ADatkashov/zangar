#!/usr/bin/env bash
# Restores a backup.sh pair into a FRESH GitLab of the same version started from this directory.
# Usage: restore.sh <dir>/<stamp> <age-identity-file>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
prefix=${1:?path prefix of the backup, without -data.tar.age}
identity=${2:?age private key file}
stamp=$(basename "$prefix")
compose=(docker compose -f "$here/compose.yaml")

(cd "$(dirname "$prefix")" && sha256sum -c --quiet "$stamp.sha256")
age -d -i "$identity" "$prefix-config.tar.age" | "${compose[@]}" exec -T gitlab tar -C /etc/gitlab -xf -
age -d -i "$identity" "$prefix-data.tar.age" |
  "${compose[@]}" exec -T gitlab sh -c "umask 077; cat >/var/opt/gitlab/backups/${stamp}_gitlab_backup.tar && chown git:git /var/opt/gitlab/backups/${stamp}_gitlab_backup.tar"
"${compose[@]}" exec -T gitlab gitlab-ctl reconfigure >/dev/null
"${compose[@]}" exec -T gitlab gitlab-ctl stop puma
"${compose[@]}" exec -T gitlab gitlab-ctl stop sidekiq
"${compose[@]}" exec -T -e GITLAB_ASSUME_YES=1 gitlab gitlab-backup restore BACKUP="$stamp"
"${compose[@]}" restart gitlab
echo "restore: done; wait for the container to be healthy, then run gitlab-rake gitlab:check and gitlab:doctor:secrets"
