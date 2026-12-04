"""DEV demo data for the device check (Samsung). NOT a test: it leaves one partner and one offer in the shared DEV Keycloak/DB on purpose.
modes (env DEMO_MODE):
  seed    create the demo partner user (kept) + onboard it through a temporary `control` user (deleted) + one Almaty offer (kept).
          Idempotent: an existing demo partner / an existing active demo offer is reused, nothing is duplicated.
  confirm confirm every PENDING booking request of the demo partner (so the phone can show `confirmed`), by ID, nothing else.
  retire  deactivate the demo partner's active offers (soft, by ID; the runtime role has no DELETE).
Env as in dev_smoke.py: HS_URL KC_URL KC_REALM KC_ADMIN_USER KC_ADMIN_PASSWORD DEV_EDGE_SECRET. Prints no secrets."""
import json, os, re, sys, time, urllib.parse
sys.path.insert(0, os.path.dirname(__file__))
import dev_smoke as sm  # noqa: E402

kc, ds, call, expect = sm.kc, sm.ds, sm.call, sm.expect
PREFIX = "hs-demo-partner"
TITLE = "[DEV demo] Home cleaning"


def wait_ready():
    s = 0
    for _ in range(300):
        try:
            s, _b = call("GET", "/actuator/health/readiness", timeout=60)
            if s == 200: return
        except Exception:
            s = 0
        time.sleep(3)
    raise AssertionError("Home Services never became ready")


def find_partner():
    s, users = kc.adm("GET", f"/users?search={PREFIX}&max=20")
    expect(s == 200, f"user search {s}")
    mine = [u for u in users if u.get("username", "").startswith(PREFIX)]
    expect(len(mine) <= 1, "more than one demo partner user: refusing to guess, clean up by hand")
    return mine[0] if mine else None


def _last_code(phone):
    s, b, _h = kc.http("GET", f"{kc.BASE}/zangar-test-sms/last?phone={urllib.parse.quote(phone)}", headers={"Authorization": "Bearer " + kc.admin_token()})
    m = re.search(r"(\d{6})", json.loads(b)["text"]) if s == 200 else None
    return m.group(1) if m else None


def partner_login(u):
    phone = (u.get("attributes", {}).get("phone_number") or [None])[0]
    expect(phone, "demo partner has no phone attribute")
    before = _last_code(phone)   # the demo partner is a REUSED user: its previous fake SMS is still "the last one", so wait for a different code

    def fresh(phone_, wait=5):
        for _ in range(120):
            c = _last_code(phone_)
            if c and c != before: return c
            time.sleep(0.5)
        raise AssertionError("no fresh fake SMS for the demo partner")
    kc.sms_code = fresh
    return kc.tokens("zangar-business", {"username": u["username"], "phone": phone})["access_token"]


def seed():
    created = None
    u = find_partner()
    if u is None:
        created = kc.create_user(PREFIX, roles=("business",))   # keeps its phone: sign-in is by phone OTP (fake SMS provider on DEV)
        u = {"id": created["id"], "username": created["username"], "attributes": {"phone_number": [created["phone"]]}}
    p = partner_login(u)
    sub = kc.verify(p)["sub"]
    if created:
        ctrl = kc.create_user("hs-control", roles=("control",), otp_secret=kc.OTP_SECRET, phone=False)
        try:
            c = kc.tokens("zangar-control", ctrl, otp=kc.totp(kc.OTP_SECRET))["access_token"]
            kc.verify(c, audience="zangar-control-api")
            s, body = call("POST", "/api/v1/control/partners", c, {"name": "DEV demo partner", "memberSubject": sub})
            expect(s == 201, f"partner onboarding failed: {s} {body}")
        finally:
            kc.delete_user(ctrl)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s} {mine}")
    active = [x for x in mine if x.get("title") == TITLE and x.get("active", True)]
    if active:
        offer = active[0]["id"]; print("DEMO_OFFER reused", offer)
    else:
        s, svc = call("POST", "/api/v1/partner/services", p, {"city": "almaty", "title": TITLE, "summary": "Demo offer for the device check",
                      "priceFrom": 15000, "masterName": "Demo Master", "included": ["Supplies"], "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60})
        expect(s == 201, f"offer create {s} {svc}"); offer = svc["id"]; print("DEMO_OFFER created", offer)
    s, cat = call("GET", "/api/v1/services?city=almaty", p)
    print("DEMO_RESULT", json.dumps({"partner_user": u["username"], "partner_created": bool(created), "offer": offer, "in_almaty_catalog": any(x["id"] == offer for x in cat)}))


def confirm():
    u = find_partner(); expect(u, "no demo partner: run seed first")
    p = partner_login(u)
    s, pend = call("GET", "/api/v1/partner/booking-requests?status=pending", p); expect(s == 200, f"pending {s} {pend}")
    done = []
    for b in pend:
        s, r = call("POST", f"/api/v1/partner/booking-requests/{b['id']}/confirm", p)
        expect(s == 200 and r["status"] == "confirmed", f"confirm {b['id']}: {s} {r}"); done.append(b["id"])
    print("DEMO_RESULT", json.dumps({"confirmed": done}))


def retire():
    u = find_partner(); expect(u, "no demo partner")
    p = partner_login(u)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s}")
    out = []
    for x in mine:
        if x.get("title") == TITLE and x.get("active", True):
            st, _b = call("POST", f"/api/v1/partner/services/{x['id']}/deactivate", p); out.append({"id": x["id"], "status": st})
    print("DEMO_RESULT", json.dumps({"deactivated": out}))


if __name__ == "__main__":
    ds._install_header_and_tolerant_admin()
    wait_ready()
    {"seed": seed, "confirm": confirm, "retire": retire}[os.environ["DEMO_MODE"]]()
