#!/bin/sh
# Runs a Gradle command and repeats it only when dependency download failed (Maven Central 429/5xx, timeouts, broken
# connections). Compilation and test failures end the build at once. Backoff: 20s, doubling, capped, plus jitter.
# POSIX sh: used inside Dockerfiles and by any CI runner.  Usage: gradle_retry.sh <command> [args...]
attempts=${GRADLE_RETRY_ATTEMPTS:-6}
log=$(mktemp)
i=1
while :; do
  "$@" >"$log" 2>&1 && { cat "$log"; exit 0; }
  cat "$log"
  if grep -Eq '[0-9]+ tests? completed, [0-9]+ failed|[A-Za-z]+Test > .* FAILED|\.java:[0-9]+: error:|Compilation failed|Some tests failed' "$log"; then exit 1; fi
  if ! grep -Eqi 'Could not (GET|HEAD|download)|(status|HTTP response) code[: ]+(429|5[0-9][0-9])|Too Many Requests|Read timed out|Connect timed out|Connection reset|Remote host terminated|Premature end of Content-Length|UnknownHostException|Temporary failure in name resolution|SSLHandshakeException|Tunnel failed' "$log"; then exit 1; fi
  [ "$i" -ge "$attempts" ] && exit 1
  delay=$((20 << (i - 1)))
  [ "$delay" -gt 240 ] && delay=240
  delay=$((delay + $(od -An -N1 -tu1 /dev/urandom) % 15))
  echo "dependency download failed, retry $i of $((attempts - 1)) in ${delay}s"
  sleep "$delay"
  i=$((i + 1))
done
