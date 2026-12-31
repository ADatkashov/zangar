#!/usr/bin/env bash
# One-way mirror of branches and tags from GitHub (the source of truth) to the self-managed GitLab, run by cron.
# Outbound only, so the GitLab allowed_cidrs need no GitHub addresses. Pull request refs are not copied.
# Env: SOURCE_URL, TARGET_URL (credentials come from a git credential helper or an SSH key, never from the URL),
# MIRROR_DIR. Branches deleted on GitHub are deleted on GitLab; do not commit on the mirrored project.
set -euo pipefail
: "${SOURCE_URL:?}" "${TARGET_URL:?}"
case $SOURCE_URL$TARGET_URL in *://*:*@*) echo "mirror: no passwords in URLs" >&2; exit 1 ;; esac
dir=${MIRROR_DIR:-/srv/gitlab/mirror.git}
export GIT_TERMINAL_PROMPT=0

[[ -d $dir ]] || git init -q --bare "$dir"
exec 9>"$dir/mirror.lock"
flock -n 9 || exit 0
git -C "$dir" fetch -q --prune --no-tags "$SOURCE_URL" '+refs/heads/*:refs/heads/*' '+refs/tags/*:refs/tags/*'
# An empty source (wrong URL, outage) must never wipe the target.
[[ -n $(git -C "$dir" for-each-ref --count=1 refs/heads) ]] || { echo "mirror: source has no branches" >&2; exit 1; }
git -C "$dir" push -q --prune "$TARGET_URL" '+refs/heads/*:refs/heads/*' '+refs/tags/*:refs/tags/*'
echo "mirror: ok"
