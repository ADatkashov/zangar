"""REAL end-to-end smoke of Home Services on DEV (Render Free + Neon Free + shared Keycloak). Not mocked.
Flow: consumer A (phone OTP, fake SMS) -> catalog + slots (Asia/Almaty) -> POST booking (pending) -> same Idempotency-Key again (no duplicate)
-> consumer B on the same slot (409 slot_taken) -> partner (admin-provisioned `business` user, onboarded by a temporary `control` user) confirms
-> consumer A sees `confirmed`. Also: 401 without a token, 403 for a consumer on partner endpoints, 409 on a repeated decision.
Prints one DEV_HS_SMOKE_RESULT json line. Users created here are deleted at the end.
Env: HS_URL KC_URL KC_REALM=zangar-dev KC_ADMIN_USER KC_ADMIN_PASSWORD DEV_EDGE_SECRET (as in the Identity DEV smoke)."""
import datetime as dt, json, os, secrets, sys, time, urllib.error, urllib.request
from zoneinfo import ZoneInfo

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "..", "platform", "identity", "tests"))
import kc  # noqa: E402
import test_dev_smoke as ds  # noqa: E402  (reuses the admin edge-secret header + tolerant admin login)

HS = os.environ["HS_URL"].rstrip("/")
ZONE = ZoneInfo("Asia/Almaty")
result = {"steps": []}


def step(name, **kw):
    result["steps"].append({"step": name, **kw})
    print("STEP", name, json.dumps(kw), flush=True)


def call(method, path, token=None, body=None, key=None, timeout=240):
    h = {"Accept": "application/json"}
    if token: h["Authorization"] = "Bearer " + token
    if key: h["Idempotency-Key"] = key
    data = None
    if body is not None:
        data = json.dumps(body).encode(); h["Content-Type"] = "application/json"
    req = urllib.request.Request(HS + path, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read(); return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read(); return e.code, (json.loads(raw) if raw[:1] in (b"{", b"[") else raw[:200].decode("utf-8", "replace"))


def expect(cond, msg):
    if not cond:
        raise AssertionError(msg)


def main():
    ds._install_header_and_tolerant_admin()
    t0 = time.time()
    for _ in range(300):   # Render Free may be asleep: the first request wakes it
        try:
            s, _b = call("GET", "/actuator/health/readiness", timeout=60)
            if s == 200: break
        except Exception:
            s = 0
        time.sleep(3)
    expect(s == 200, "Home Services never became ready")
    result["wake_seconds"] = round(time.time() - t0, 1)
    step("ready", seconds=result["wake_seconds"])

    expect(call("GET", "/api/v1/services")[0] == 401, "no token must be 401")

    # --- identities -------------------------------------------------------------------------------------------------
    phoneA, tokA = ds.signin("zangar-client"); a = tokA["access_token"]
    phoneB, tokB = ds.signin("zangar-client"); b = tokB["access_token"]
    partner = kc.create_user("hs-partner", roles=("business",))
    p = kc.tokens("zangar-business", partner)["access_token"]
    claims = kc.verify(p)
    ctrl = kc.create_user("hs-control", roles=("control",), otp_secret=kc.OTP_SECRET, phone=False)
    created_users = [partner, ctrl]
    my_offers = []   # IDs of the offers created by THIS run: the only ones deactivated at the end
    try:
        c = kc.tokens("zangar-control", ctrl, otp=kc.totp(kc.OTP_SECRET))["access_token"]
        cclaims = kc.verify(c, audience="zangar-control-api")   # the Control token must carry the Control audience (ADR-008)
        expect("control" in (cclaims.get("roles") or []), "control token must hold the control role")
        s, _e = call("POST", "/api/v1/control/partners", a, {"name": "x", "memberSubject": "x"}); expect(s == 403, f"consumer token on control API must be 403, got {s}")
        s, _e = call("POST", "/api/v1/control/partners", p, {"name": "x", "memberSubject": "x"}); expect(s == 403, f"business token on control API must be 403, got {s}")
        step("identities", consumer_a=True, consumer_b=True, partner_role=claims.get("roles") or claims.get("realm_access"), azp=claims.get("azp"))

        # --- onboarding + catalog ------------------------------------------------------------------------------------
        rid = secrets.token_hex(3)
        s, body = call("POST", "/api/v1/control/partners", c, {"name": f"DEV smoke {rid}", "memberSubject": claims["sub"]})
        expect(s == 201, f"partner onboarding failed: {s} {body}")
        s, body = call("GET", "/api/v1/partner/services", a); expect(s == 403, f"consumer on partner endpoint must be 403, got {s}")
        offer = {"city": "almaty", "title": f"[DEV smoke] Cleaning {rid}", "summary": "Smoke test offer", "priceFrom": 15000,
                 "masterName": "Smoke Master", "included": ["Supplies"], "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60}
        s, svc = call("POST", "/api/v1/partner/services", p, offer); expect(s == 201, f"offer create {s} {svc}")
        sid = svc["id"]; my_offers.append(sid)
        s, cat = call("GET", "/api/v1/services?city=almaty", a)
        expect(s == 200 and any(x["id"] == sid for x in cat), "offer must be in the Almaty catalog")
        step("catalog", almaty_offers=len(cat), offer=sid)

        day = (dt.datetime.now(ZONE) + dt.timedelta(days=2)).date()
        s, slots = call("GET", f"/api/v1/services/{sid}/slots?date={day}", a)
        expect(s == 200 and len(slots) == 9 and all(x["available"] for x in slots), f"slots: {s} {slots}")
        first_dt = dt.datetime.fromisoformat(slots[0]["start"])
        expect(first_dt.utcoffset() == first_dt.astimezone(ZONE).utcoffset() and first_dt.hour == 9, "slots must be on the Asia/Almaty wall clock")
        slot = slots[3]["start"]
        step("slots", day=str(day), count=len(slots), first=slots[0]["start"])

        # --- consumer A creates, retries, B collides ----------------------------------------------------------------
        key = "dev-" + secrets.token_hex(8)
        req = {"serviceId": sid, "slot": slot, "street": "Abay Ave 1", "apartment": "12"}
        s, first = call("POST", "/api/v1/booking-requests", a, req, key); expect(s == 201 and first["status"] == "pending", f"create {s} {first}")
        s, again = call("POST", "/api/v1/booking-requests", a, req, key); expect(s == 200 and again["id"] == first["id"], f"replay must return the same booking, got {s}")
        s, mine = call("GET", "/api/v1/booking-requests", a); expect(len([x for x in mine if x["id"] == first["id"]]) == 1, "no duplicate on resubmission")
        s, err = call("POST", "/api/v1/booking-requests", a, {**req, "street": "Other 5"}, key); expect(s == 422 and err["code"] == "idempotency_key_reused", f"key reuse {s} {err}")
        s, err = call("POST", "/api/v1/booking-requests", b, req, "dev-" + secrets.token_hex(8)); expect(s == 409 and err["code"] == "slot_taken", f"busy slot {s} {err}")
        s, slots2 = call("GET", f"/api/v1/services/{sid}/slots?date={day}", b); expect([x for x in slots2 if x["start"] == slot][0]["available"] is False, "busy slot must be unavailable")
        step("booking", booking=first["id"], status=first["status"], replay_status=200, conflict=409)

        # --- partner decides, consumer sees it ----------------------------------------------------------------------
        s, pend = call("GET", "/api/v1/partner/booking-requests?status=pending", p); expect(s == 200 and any(x["id"] == first["id"] for x in pend), "partner must see the pending request")
        s, other = call("POST", f"/api/v1/partner/booking-requests/{first['id']}/confirm", b); expect(s == 403, "consumer must not confirm")
        s, done = call("POST", f"/api/v1/partner/booking-requests/{first['id']}/confirm", p); expect(s == 200 and done["status"] == "confirmed", f"confirm {s} {done}")
        s, cur = call("GET", f"/api/v1/booking-requests/{first['id']}", a); expect(s == 200 and cur["status"] == "confirmed", f"consumer must see confirmed, got {cur}")
        s, err = call("POST", f"/api/v1/partner/booking-requests/{first['id']}/confirm", p); expect(s == 409 and err["code"] == "invalid_state", f"second decision {s} {err}")
        s, hidden = call("GET", f"/api/v1/booking-requests/{first['id']}", b); expect(s == 404, "another consumer must not see the booking")
        step("confirmation", booking=first["id"], pending_to="confirmed", consumer_sees="confirmed")
        result["ok"] = True
    finally:
        for oid in my_offers:   # soft removal by ID, only what this run created (the runtime role has no DELETE)
            try:
                st, _b = call("POST", f"/api/v1/partner/services/{oid}/deactivate", p)
                print("DEACTIVATED_OFFER", oid, st, flush=True)
                result.setdefault("deactivated", []).append({"id": oid, "status": st})
            except Exception as e:
                print("could not deactivate offer", oid, type(e).__name__, flush=True)
        for u in created_users:
            try: kc.delete_user(u)
            except Exception as e: print("cleanup failed for a test user:", type(e).__name__)
        res = kc.cleanup_issued_users(); print("DEV_CLEANUP_RESULT " + json.dumps(res), flush=True)
        result["cleanup"] = res
        print("DEV_HS_SMOKE_RESULT " + json.dumps(result), flush=True)


if __name__ == "__main__":
    main()
