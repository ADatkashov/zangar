"""REAL deployment smoke on the Render Free origin (HTTPS). Not mocked: phone OTP with the fake SMS provider (code read through the
admin-protected test endpoint, which needs the edge secret), PKCE, refresh rotation + reuse rejection, logout, wrong code, concurrency
(1/3/5/10 parallel sign-ins) and, optionally, a Render restart with session persistence. Prints one DEV_SMOKE_RESULT json line.
Env: KC_URL KC_REALM=zangar-dev KC_ADMIN_USER KC_ADMIN_PASSWORD DEV_EDGE_SECRET [RENDER_API_KEY SID DEV_RESTART=1]."""
import json, os, statistics, threading, time, unittest, urllib.request
import kc
from kc import BASE, http, new_phone, phone_start, refresh, sms_code, submit, token, verify

EDGE = os.environ.get("DEV_EDGE_SECRET")
TIMEOUT = int(os.environ.get("KC_HTTP_TIMEOUT", "180"))


def _install_header_and_tolerant_admin():
    real = kc.http

    def with_header(method, url, data=None, headers=None, opener=None, form=False):
        hd = dict(headers or {})
        if EDGE and ("/admin/" in url or "/realms/master" in url):
            hd["X-Zangar-Edge-Secret"] = EDGE
        return real(method, url, data, hd, opener, form)
    kc.http = with_header

    cache = {"t": None, "at": 0.0}
    lock = threading.Lock()

    def admin_token():
        with lock:   # password hashing costs seconds at 0.1 CPU: one token serves all polls for 45 s
            if cache["t"] and time.time() - cache["at"] < 45:
                return cache["t"]
            cache["t"], cache["at"] = _mint(), time.time()
            return cache["t"]

    def _mint():
        pw = os.environ["KC_ADMIN_PASSWORD"]
        for cand in dict.fromkeys([pw, pw.strip()]):
            s, b, _ = kc.http("POST", f"{kc.KC}/realms/master/protocol/openid-connect/token",
                              {"grant_type": "password", "client_id": "admin-cli", "username": os.environ["KC_ADMIN_USER"], "password": cand}, form=True)
            if s == 200:
                return json.loads(b)["access_token"]
        raise AssertionError(f"admin login failed {s}")
    kc.admin_token = admin_token


def signin(client="zangar-client"):
    phone = new_phone()
    op, ver, s, body, _ = phone_start(client, phone)
    code = sms_code(phone, wait=150)
    r = submit(op, body, "code", code, client, ver)
    assert r.code, f"no authorization code: {r.status} location={str(r.headers.get('Location'))[:260]} body={r.text[:120]}"
    s, b, _ = token(client, r.code, ver)
    assert s == 200, f"token exchange {s} {b[:120]}"
    return phone, json.loads(b)


def pct(xs, p):
    xs = sorted(xs)
    return round(xs[min(len(xs) - 1, int(round(p * (len(xs) - 1))))], 2)


def wait_ready(url, limit=900):
    t0 = time.time()
    while time.time() - t0 < limit:
        try:
            with urllib.request.urlopen(url + "/health/ready", timeout=30) as r:
                if r.status == 200:
                    return round(time.time() - t0, 1)
        except Exception:
            pass
        time.sleep(3)
    raise AssertionError("not ready")


@unittest.skipUnless(os.environ.get("KC_URL", "").startswith("https://") and EDGE, "needs the deployed origin and DEV_EDGE_SECRET")
class DevSmoke(unittest.TestCase):
    def _cleanup(self):
        res = kc.cleanup_issued_users()
        print("DEV_CLEANUP_RESULT " + json.dumps(res), flush=True)
        self.assertEqual(0, res["left"], "every user created by this run must be gone")
        self.assertEqual(0, res["skipped_privileged"], "a test user must never hold a privileged role")

    def test_real_origin(self):
        _install_header_and_tolerant_admin()
        self.addCleanup(self._cleanup)   # runs even when an assertion below fails
        print("RUN_ID", kc.RUN_ID, flush=True)
        m = {}
        def stage(name, **kv):
            m.update(kv); print("STAGE", name, json.dumps(kv), flush=True)
        # discovery + keys + algorithms
        t = time.time()
        s, b, _ = http("GET", f"{BASE}/.well-known/openid-configuration")
        m["discovery_s"] = round(time.time() - t, 2)
        self.assertEqual(200, s)
        d = json.loads(b)
        self.assertEqual(BASE, d["issuer"])
        self.assertIn("S256", d["code_challenge_methods_supported"])
        self.assertTrue(all(v.startswith("https://") for k, v in d.items() if k.endswith("_endpoint") and isinstance(v, str)), "every endpoint is https")
        s, b, _ = http("GET", d["jwks_uri"]); self.assertEqual(200, s); self.assertTrue(json.loads(b)["keys"])
        stage("discovery", jwks_ok=True, discovery_s=m["discovery_s"])

        # phone OTP sign-in, token content, no personal data in the token
        t = time.time(); phone, tk = signin(); m["otp_signin_s"] = round(time.time() - t, 1)
        stage("otp_signin", otp_signin_s=m["otp_signin_s"])
        claims = verify(tk["access_token"]); self.assertIn("consumer", claims["roles"])
        self.assertNotIn(phone.lstrip("+")[-8:], json.dumps(claims)); self.assertNotIn("phone_number", claims)

        # refresh rotation + reuse rejection
        t = time.time(); s, b, _ = refresh("zangar-client", tk["refresh_token"]); m["refresh_s"] = round(time.time() - t, 2)
        self.assertEqual(200, s); tk2 = json.loads(b)
        self.assertNotEqual(tk["refresh_token"], tk2["refresh_token"])
        self.assertNotEqual(200, refresh("zangar-client", tk["refresh_token"])[0], "an already-rotated refresh token must be rejected")
        stage("rotation", rotation_ok=True, refresh_s=m["refresh_s"])

        # logout revokes the session
        _, tk3 = signin()
        s, _, _ = http("POST", f"{BASE}/protocol/openid-connect/logout", {"client_id": "zangar-client", "refresh_token": tk3["refresh_token"]}, form=True)
        self.assertIn(s, (200, 204)); self.assertNotEqual(200, refresh("zangar-client", tk3["refresh_token"])[0]); stage("logout", logout_ok=True)

        # wrong code is refused and does not authenticate
        ph = new_phone(); op, ver, _, body, _ = phone_start("zangar-client", ph); real = sms_code(ph, wait=150)
        wrong = "000000" if real != "000000" else "111111"
        self.assertIsNone(submit(op, body, "code", wrong, "zangar-client", ver).code); stage("wrong_otp", wrong_otp_refused=True)

        # concurrency
        conc = {}
        for n in (1, 3, 5, 10):
            lat, fail = [], []
            def one():
                t0 = time.time()
                try: signin(); lat.append(time.time() - t0)
                except Exception as e: fail.append(str(e)[:80])
            th = [threading.Thread(target=one) for _ in range(n)]
            t0 = time.time(); [x.start() for x in th]; [x.join() for x in th]
            conc[str(n)] = {"ok": len(lat), "failed": len(fail), "wall_s": round(time.time() - t0, 1),
                            "p50_s": pct(lat, 0.5) if lat else None, "max_s": round(max(lat), 1) if lat else None, "errors": fail[:2]}
            print("STAGE concurrency", n, json.dumps(conc[str(n)]), flush=True)
        m["concurrency"] = conc

        # restart + session persistence (Render restart = cold process start, state stays in Neon)
        if os.environ.get("DEV_RESTART") == "1":
            _, live = signin()
            req = urllib.request.Request(f"https://api.render.com/v1/services/{os.environ['SID']}/restart", data=b"", method="POST",
                                         headers={"Authorization": "Bearer " + os.environ["RENDER_API_KEY"]})
            urllib.request.urlopen(req, timeout=60)
            time.sleep(15)
            m["restart_ready_s"] = wait_ready(KC_URL := os.environ["KC_URL"])
            s, b, _ = refresh("zangar-client", live["refresh_token"]); self.assertEqual(200, s, "session created before the restart must refresh after it")
            m["session_survived_restart"] = True
            t = time.time(); signin(); m["signin_after_restart_s"] = round(time.time() - t, 1)
        print("DEV_SMOKE_RESULT " + json.dumps(m))
        self.assertTrue(all(c["failed"] == 0 for c in conc.values()), conc)


if __name__ == "__main__":
    unittest.main()
