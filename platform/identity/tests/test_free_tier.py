"""Render FREE viability on a real stack limited to 512 MB RAM (no swap) and 0.1 CPU (compose.free.yml).
Measures and asserts: cold start after a "spin-down" (container restart), memory peak and no OOM kill, then the real flows:
OIDC discovery + JWKS, phone OTP sign-in (Authorization Code + PKCE), refresh with rotation, logout (token revoked), and that a
session created BEFORE the restart still refreshes AFTER it (sessions live in PostgreSQL, so the Render free sleep loses nothing).
Skipped unless IDENTITY_FREE_TIER_TESTS=1. Prints a JSON line with the measurements (used in docs/free-tier.md)."""
import json, os, subprocess, time, unittest
import kc
from kc import BASE, create_user, delete_user, http, new_phone, refresh, token, login, tokens, verify

CONTAINER = os.environ.get("KC_CONTAINER", "zangar-identity-keycloak-1")
MAX_PEAK_MIB = int(os.environ.get("FREE_MAX_PEAK_MIB", "490"))
READY = os.environ.get("KC_READY_URL", "http://127.0.0.1:8180/health/ready")


def sh(*c):
    return subprocess.run(list(c), capture_output=True, text=True, check=True).stdout.strip()


def wait_ready(limit=900):
    t0 = time.time()
    while time.time() - t0 < limit:
        try:
            if http("GET", READY)[0] == 200:
                return time.time() - t0
        except Exception:
            pass
        st = subprocess.run(["docker", "inspect", "-f", "{{.State.Status}}", CONTAINER], capture_output=True, text=True).stdout.strip()
        if st in ("exited", "dead"):
            break   # the process died: waiting longer cannot help, report why below
        time.sleep(2)
    state = subprocess.run(["docker", "inspect", "-f", "status={{.State.Status}} oom={{.State.OOMKilled}} exit={{.State.ExitCode}} restarts={{.RestartCount}} started={{.State.StartedAt}}", CONTAINER], capture_output=True, text=True).stdout.strip()
    stats = subprocess.run(["docker", "stats", "--no-stream", "--format", "mem={{.MemUsage}} cpu={{.CPUPerc}}", CONTAINER], capture_output=True, text=True).stdout.strip()
    logs = subprocess.run(["docker", "logs", "--tail", "25", CONTAINER], capture_output=True, text=True)
    tail = " | ".join(l[:180] for l in (logs.stdout + logs.stderr).splitlines()[-12:])
    raise AssertionError(f"not ready (waited {time.time() - t0:.0f}s of {limit}s): {state}; {stats}; last logs: {tail}")


def mem_mib(path):
    out = subprocess.run(["docker", "exec", CONTAINER, "cat", path], capture_output=True, text=True).stdout.strip()
    return int(out) / 1048576 if out.isdigit() else -1


@unittest.skipUnless(os.environ.get("IDENTITY_FREE_TIER_TESTS") == "1", "set IDENTITY_FREE_TIER_TESTS=1")
class RenderFree(unittest.TestCase):
    def test_free_tier_end_to_end(self):
        m = {}
        limit = int(sh("docker", "inspect", "-f", "{{.HostConfig.Memory}}", CONTAINER)) / 1048576
        cpus = int(sh("docker", "inspect", "-f", "{{.HostConfig.NanoCpus}}", CONTAINER)) / 1e9
        self.assertEqual((512, 0.1), (round(limit), round(cpus, 2)), "container is not running with the Render Free limits")
        m["first_ready_s"] = round(wait_ready())

        u = create_user("free", ["consumer"])
        try:
            t0 = time.time()
            self.assertEqual(200, http("GET", f"{BASE}/.well-known/openid-configuration")[0])
            self.assertEqual(200, http("GET", f"{BASE}/protocol/openid-connect/certs")[0])
            tk = tokens("zangar-client", u)                       # phone OTP sign-in + code exchange (PKCE S256)
            m["login_s"] = round(time.time() - t0, 1)
            claims = verify(tk["access_token"])
            self.assertEqual("consumer", [r for r in claims["roles"]][0])
            t1 = time.time()
            s, b, _ = refresh("zangar-client", tk["refresh_token"])
            self.assertEqual(200, s)
            tk2 = json.loads(b)
            m["refresh_s"] = round(time.time() - t1, 2)
            self.assertNotEqual(tk["refresh_token"], tk2["refresh_token"])
            self.assertNotEqual(200, refresh("zangar-client", tk["refresh_token"])[0], "rotated refresh token must be rejected")

            # logout revokes the session: its refresh token stops working
            s, _, _ = http("POST", f"{BASE}/protocol/openid-connect/logout", {"client_id": "zangar-client", "refresh_token": tk2["refresh_token"]}, form=True)
            self.assertIn(s, (200, 204))
            self.assertNotEqual(200, refresh("zangar-client", tk2["refresh_token"])[0])

            # --- spin-down / wake-up: a session created now must survive a cold restart of the process
            live = tokens("zangar-client", u)
            sh("docker", "restart", "-t", "20", CONTAINER)
            m["cold_start_ready_s"] = round(wait_ready())
            s, b, _ = refresh("zangar-client", live["refresh_token"])
            self.assertEqual(200, s, "session created before the restart must still refresh after it")
            m["post_restart_refresh_ok"] = True
            # a brand-new login also works right after waking up
            t2 = time.time(); tokens("zangar-client", u); m["login_after_wake_s"] = round(time.time() - t2, 1)
        finally:
            delete_user(u)

        m["peak_mib"] = round(mem_mib("/sys/fs/cgroup/memory.peak"))
        m["current_mib"] = round(mem_mib("/sys/fs/cgroup/memory.current"))
        m["oom_killed"] = sh("docker", "inspect", "-f", "{{.State.OOMKilled}}", CONTAINER) == "true"
        m["restart_count"] = int(sh("docker", "inspect", "-f", "{{.RestartCount}}", CONTAINER))
        print("FREE_TIER_RESULT " + json.dumps(m))
        self.assertFalse(m["oom_killed"], "OOM killed under the 512 MB limit")
        self.assertLessEqual(m["peak_mib"], MAX_PEAK_MIB, f"memory peak {m['peak_mib']} MiB leaves no headroom in 512 MiB")


if __name__ == "__main__":
    unittest.main()
