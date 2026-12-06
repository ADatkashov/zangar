#!/usr/bin/env python3
"""Read/write ONE Render service environment variable through the Render API. Values travel only over stdin/stdout (never argv),
an empty value is refused. Env: RENDER_API_KEY, SID (service id).   render_env.py put KEY  < value     render_env.py get KEY     render_env.py envfile KEY ENVNAME  (GITHUB_ENV lines, exact value)"""
import json, os, sys, urllib.error, urllib.request

API = "https://api.render.com/v1/services/%s/env-vars/%s"


def call(method, key, body=None):
    req = urllib.request.Request(API % (os.environ["SID"], key), data=body, method=method,
                                 headers={"Authorization": "Bearer " + os.environ["RENDER_API_KEY"], "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read() or b"{}")


def main(argv):
    if len(argv) not in (3, 4) or argv[1] not in ("put", "get", "envfile") or (argv[1] == "envfile") != (len(argv) == 4):
        sys.exit(__doc__)
    cmd, key = argv[1], argv[2]
    if cmd == "envfile":   # emit GITHUB_ENV syntax with the EXACT value (bash $(...) would drop a trailing newline)
        import secrets
        name = argv[3]
        value = call("GET", key).get("value", "")
        delim = "ZG_" + secrets.token_hex(12)
        if value:   # register the secret with the runner so it is masked in every later log line (stderr: stdout goes to GITHUB_ENV)
            for part in value.splitlines():
                if part:
                    sys.stderr.write("::add-mask::%s\n" % part)
        sys.stdout.write("%s<<%s\n%s\n%s\n" % (name, delim, value, delim))
        return
    if not key.replace("_", "").isalnum():
        sys.exit("bad key")
    try:
        if cmd == "put":
            value = sys.stdin.read().rstrip("\r\n")   # `cut`/`echo` append a newline that would silently become part of a secret
            if not value:
                sys.exit("refusing to write an empty value")
            call("PUT", key, json.dumps({"value": value}).encode())
        else:
            sys.stdout.write(call("GET", key).get("value", ""))
    except urllib.error.HTTPError as e:
        if cmd == "get" and e.code == 404:
            return
        sys.exit("render api error %s for %s %s" % (e.code, cmd, key))   # never echo the body: it may contain values


if __name__ == "__main__":
    main(sys.argv)
