#!/usr/bin/env python3
"""Read/write ONE Render service environment variable through the Render API. Values travel only over stdin/stdout (never argv),
an empty value is refused. Env: RENDER_API_KEY, SID (service id).   render_env.py put KEY  < value     render_env.py get KEY"""
import json, os, sys, urllib.error, urllib.request

API = "https://api.render.com/v1/services/%s/env-vars/%s"


def call(method, key, body=None):
    req = urllib.request.Request(API % (os.environ["SID"], key), data=body, method=method,
                                 headers={"Authorization": "Bearer " + os.environ["RENDER_API_KEY"], "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read() or b"{}")


def main(argv):
    if len(argv) != 3 or argv[1] not in ("put", "get"):
        sys.exit(__doc__)
    cmd, key = argv[1], argv[2]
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
