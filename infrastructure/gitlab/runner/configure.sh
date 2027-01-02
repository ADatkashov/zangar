#!/usr/bin/env bash
# Renders config.toml from ../runner-config.example.toml. The runner authentication token is read from a file,
# never from an argument or the environment.
# Usage: configure.sh <gitlab-url> <token-file> [config-dir] [internal-address-of-gitlab]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
url=${1:?gitlab url}
token_file=${2:?file with the glrt- token}
config_dir=${3:-/etc/gitlab-runner}
token=$(tr -d '[:space:]' <"$token_file")
[[ $url =~ ^https?://[A-Za-z0-9.:-]+$ && $token =~ ^[A-Za-z0-9._-]+$ ]] || { echo "configure: invalid url or token" >&2; exit 1; }
umask 077
mkdir -p "$config_dir"
sed -e "s#https://gitlab.example.invalid#$url#" -e "s#SET-ON-THE-HOST-ONLY#$token#" \
  "$here/../runner-config.example.toml" >"$config_dir/config.toml"
if [[ -n ${4:-} ]]; then
  [[ $4 =~ ^[0-9.]+$ ]] || { echo "configure: invalid address" >&2; exit 1; }
  host=${url#*://}
  host=${host%%:*}
  sed -i "s#^  \[runners.docker\]#&\n    extra_hosts = [\"$host:$4\", \"registry.$host:$4\"]#" "$config_dir/config.toml"
fi
echo "configure: wrote $config_dir/config.toml"
