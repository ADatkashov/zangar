"""Local performance probe of the production-style image under the Render `standard` limits (1 CPU, 2 GB; see compose.yml).
Not a CI gate (CI runners differ); results go to docs/performance.md. Needs the local stack and fake SMS.
Usage: LOGIN_WORKERS=16 python tests/perf.py [users=300] [seconds=45]  (users >= workers x seconds / 10 keeps each number under 5 SMS/hour)"""
import json, os, statistics, subprocess, sys, threading, time
import kc
from kc import create_user, delete_user, http, new_session, form_action, pkce, auth_url, token as exchange

USERS = int(sys.argv[1]) if len(sys.argv) > 1 else 30
SECONDS = int(sys.argv[2]) if len(sys.argv) > 2 else 45
CONTAINER = "zangar-identity-keycloak-1"


def sample():
    out = subprocess.run(["docker", "stats", "--no-stream", "--format", "{{.MemUsage}}|{{.CPUPerc}}", CONTAINER], capture_output=True, text=True).stdout.strip()
    mem, cpu = out.split("|")
    used = mem.split("/")[0].strip()
    val = float(used[:-3]) * (1024 if used.endswith("GiB") else 1)
    return val, float(cpu.strip("%"))


def metrics():
    t = http("GET", "http://127.0.0.1:9000/metrics")[1]
    def g(name, label=None):
        tot = 0.0
        for l in t.splitlines():
            if l.startswith(name + "{") and (label is None or label in l):
                tot += float(l.rsplit(" ", 1)[1])
        return tot
    return {"heap_mb": g("jvm_memory_used_bytes", 'area="heap"') / 1e6, "nonheap_mb": g("jvm_memory_used_bytes", 'area="nonheap"') / 1e6,
            "heap_max_mb": g("jvm_memory_max_bytes", 'area="heap"') / 1e6, "db_active": g("agroal_active_count"), "db_awaiting": g("agroal_awaiting_count")}


def pg_connections():
    r = subprocess.run(["docker", "exec", "zangar-identity-keycloak-db-1", "psql", "-U", "keycloak_db_user", "-d", "keycloak", "-tAc",
                        "select count(*) from pg_stat_activity where datname='keycloak'"], capture_output=True, text=True)
    return int(r.stdout.strip() or 0)


class Admin:
    def __init__(self): self.t, self.at = None, 0
    def token(self):
        if time.time() - self.at > 40:
            self.t, self.at = kc.admin_token(), time.time()
        return self.t


A = Admin()


def sms(phone):
    for _ in range(40):
        s, b, _h = http("GET", f"{kc.BASE}/zangar-test-sms/last?phone={kc.urllib.parse.quote(phone)}", headers={"Authorization": "Bearer " + A.token()})
        if s == 200:
            return kc.re.search(r"(\d{6})", json.loads(b)["text"]).group(1)
        time.sleep(0.1)
    raise RuntimeError("no sms")


def full_login(user):
    """Complete browser flow: authorize -> phone -> SMS code -> token. Returns (seconds, tokens)."""
    t0 = time.time()
    v, ch = pkce()
    op = new_session()
    s, page, _ = http("GET", auth_url("zangar-client", ch), opener=op)
    s, body, _ = http("POST", form_action(page, 'name="phone"'), {"phone": user["phone"]}, opener=op, form=True)
    if not form_action(body, 'name="code"'):
        raise RuntimeError("no code form (rate limited?)")
    s, _b, h = http("POST", form_action(body, 'name="code"'), {"code": sms(user["phone"])}, opener=op, form=True)
    code = kc.urllib.parse.parse_qs(kc.urllib.parse.urlparse(h.get("Location", "")).query).get("code", [None])[0]
    if not code:
        raise RuntimeError("no auth code")
    s, b, _ = exchange("zangar-client", code, v)
    if s != 200:
        raise RuntimeError("token " + str(s))
    return time.time() - t0, json.loads(b)


def pct(xs, p):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(len(xs) * p))] if xs else float("nan")


def run(workers, fn, seconds):
    lat, errs, stop = [], [0], time.time() + seconds
    def w(i):
        while time.time() < stop:
            try:
                lat.append(fn(i))
            except Exception:
                errs[0] += 1
    ts = [threading.Thread(target=w, args=(i,)) for i in range(workers)]
    [t.start() for t in ts]
    peak = [0.0, 0.0, 0]
    while any(t.is_alive() for t in ts):
        m, c = sample()
        peak = [max(peak[0], m), max(peak[1], c), max(peak[2], pg_connections())]
        time.sleep(2)
    [t.join() for t in ts]
    return {"n": len(lat), "errors": errs[0], "rps": round(len(lat) / seconds, 2), "p50": round(pct(lat, .5), 3), "p95": round(pct(lat, .95), 3),
            "p99": round(pct(lat, .99), 3), "peak_rss_mib": round(peak[0]), "peak_cpu_pct": round(peak[1]), "peak_pg_conns": peak[2]}


if __name__ == "__main__":
    result = {"limits": "1 CPU / 2 GiB", "idle": {"rss_mib": round(sample()[0]), **{k: round(v) for k, v in metrics().items()}, "pg_conns": pg_connections()}}
    users = [create_user("perf", ["consumer"]) for _ in range(USERS)]
    # NOTE: a refresh worker only uses tokens it owns (index sets are disjoint).
    try:
        # phone numbers are limited to 5 SMS/hour: spread logins over many users, one login per user per round
        toks, counter, lock = {}, [0], threading.Lock()

        def login_round(i):
            with lock:                       # each user logs in at most a few times: the 5 SMS/hour/phone limit is real
                counter[0] += 1
                u = users[counter[0] % len(users)]
            d, t = full_login(u)
            toks[u["id"]] = t
            return d
        WL = int(os.environ.get("LOGIN_WORKERS", "16"))
        result[f"login_{WL}_workers"] = run(WL, login_round, SECONDS)
        have = list(toks.values())
        mine = {w: list(range(w, len(have), 16)) for w in range(16)}

        def refresh_one(i):                  # workers own disjoint tokens: parallel refresh of ONE token would (correctly) revoke the family
            t0 = time.time()
            idx = mine[i][int(time.time() * 1000) % len(mine[i])] if mine[i] else None
            if idx is None:
                time.sleep(1); raise RuntimeError("no token")
            s, b, _ = kc.refresh("zangar-client", have[idx]["refresh_token"])
            if s != 200:
                raise RuntimeError("refresh " + str(s))
            have[idx] = json.loads(b)
            return time.time() - t0
        result["refresh_16_workers"] = run(16, refresh_one, SECONDS)
        result["after_load"] = {"rss_mib": round(sample()[0]), **{k: round(v) for k, v in metrics().items()}}
    finally:
        for u in users:
            try: delete_user(u)
            except Exception: pass
    print(json.dumps(result, indent=1))
