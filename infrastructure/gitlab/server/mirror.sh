#!/usr/bin/env bash
# One-way mirror of branches and tags from GitHub (the source of truth) to the self-managed GitLab, run by cron.
# Outbound only, so the GitLab allowed_cidrs need no GitHub addresses. Pull request refs are not copied.
# Env: SOURCE_URL, TARGET_URL (credentials come from a git credential helper or an SSH key, never from the URL),
# MIRROR_DIR. Branches deleted on GitHub are deleted on GitLab; do not commit on the mirrored project.
set -euo pipefail
: "${SOURCE_URL:?}" "${TARGET_URL:?}"
for url in "$SOURCE_URL" "$TARGET_URL"; do
  [[ ! $url =~ ^[a-z+]+://[^/@]*:[^/@]*@ ]] || { echo "mirror: no passwords in URLs" >&2; exit 1; }
done
dir=${MIRROR_DIR:-/srv/gitlab/mirror.git}
export GIT_TERMINAL_PROMPT=0

[[ -d $dir ]] || git init -q --bare "$dir"
exec 9>"$dir/mirror.lock"
flock -n 9 || exit 0
git -C "$dir" fetch -q --prune --no-tags "$SOURCE_URL" '+refs/heads/*:refs/heads/*' '+refs/tags/*:refs/tags/*'
# An empty source (wrong URL, outage) must never wipe the target.
[[ -n $(git -C "$dir" for-each-ref --count=1 refs/heads) ]] || { echo "mirror: source has no branches" >&2; exit 1; }
# main is protected on GitHub and only moves forward. Anything else means a wrong source: keep the target.
target_main=$(git -C "$dir" ls-remote "$TARGET_URL" refs/heads/main | cut -f1)
if [[ -n $target_main ]] && ! git -C "$dir" merge-base --is-ancestor "$target_main" refs/heads/main 2>/dev/null; then
  echo "mirror: main of the source does not contain main of the target; nothing pushed" >&2
  exit 1
fi
git -C "$dir" push -q --prune "$TARGET_URL" '+refs/heads/*:refs/heads/*' '+refs/tags/*:refs/tags/*'
echo "mirror: ok"
