"""Sleep/wake probe for the REAL Render Free origin. `prepare` signs in and stores the refresh token in STATE_FILE (ephemeral runner temp);
`verify` (run after >= 17 minutes WITHOUT any request) times the first request, waits for readiness and checks the pre-sleep session still
refreshes. Env as test_dev_smoke (KC_URL, KC_REALM, DEV_EDGE_SECRET, KC_ADMIN_*). Prints one DEV_IDLE_RESULT json line."""
import json, os, sys, time, urllib.request
import test_dev_smoke as t
import kc

STATE = os.environ["STATE_FILE"]


def main(mode):
    t._install_header_and_tolerant_admin()
    if mode == "prepare":
        _, tk = t.signin()
        with open(STATE, "w") as f:
            os.chmod(STATE, 0o600); json.dump({"rt": tk["refresh_token"], "at": time.time()}, f)
        print("DEV_IDLE_PREPARED", flush=True)
        return
    st = json.load(open(STATE))
    m = {"idle_s": round(time.time() - st["at"])}
    t0 = time.time()
    first = None
    while time.time() - t0 < 900:
        try:
            with urllib.request.urlopen(os.environ["KC_URL"] + "/realms/" + kc.REALM + "/.well-known/openid-configuration", timeout=300) as r:
                first = r.status
                break
        except Exception as e:
            first = str(e)[:60]
            time.sleep(3)
    m["first_request_s"] = round(time.time() - t0, 1)
    m["first_request_status"] = first
    m["ready_s"] = t.wait_ready(os.environ["KC_URL"]) if first != 200 else 0.0
    s, b, _ = kc.refresh("zangar-client", st["rt"])
    m["pre_sleep_session_refreshed"] = (s == 200)
    t1 = time.time(); t.signin(); m["signin_after_wake_s"] = round(time.time() - t1, 1)
    print("DEV_IDLE_RESULT " + json.dumps(m), flush=True)
    sys.exit(0 if s == 200 else 1)


if __name__ == "__main__":
    main(sys.argv[1])
