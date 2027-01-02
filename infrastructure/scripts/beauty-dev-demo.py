"""One synthetic Beauty salon on DEV for device checks, and one booking walked through it (DEV only, not a load test).

Everything goes through the public and Control APIs, as the apps do; no SQL. Idempotent: the demo owner, salon, services and
specialists are reused. The salon stays; the check booking is cancelled and its temporary client is deleted.
Env: SID RENDER_API_KEY BEAUTY_URL KC_URL KC_REALM=zangar-dev KC_ADMIN_USER KC_ADMIN_PASSWORD DEV_EDGE_SECRET.
Prints ids and statuses only: no tokens, phones or codes. Needs the DEV Control test account (Home Services device fixtures)."""
import base64, datetime, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request, uuid
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "platform/identity/tests"), str(ROOT / "services/home-services/ops")]
# The DEV fixture helpers import the Home Services smoke, which reads HS_URL on import; nothing here calls Home Services.
os.environ.setdefault("HS_URL", "http://unused.invalid")
import beauty_demo_deletion  # noqa: E402
import beauty_demo_promo  # noqa: E402
import beauty_demo_scenarios  # noqa: E402
import beauty_demo_states  # noqa: E402
import dev_curated  # noqa: E402
import kc  # noqa: E402
import test_dev_smoke as ds  # noqa: E402  (admin edge-secret header + tolerant sign-in)

BEAUTY = os.environ["BEAUTY_URL"].rstrip("/")
ZONE = ZoneInfo("Asia/Almaty")
OWNER_PREFIX = "beauty-demo-owner"
SALON = "[DEV demo] Beauty Salon"
SERVICES = (
    {"titleRu": "[DEV demo] Стрижка", "titleKk": "[DEV demo] Шаш қию", "titleEn": "[DEV demo] Haircut",
     "priceType": "fixed", "priceFromTenge": 5000, "durationMinutes": 60, "bufferMinutes": 15, "active": True},
    {"titleRu": "[DEV demo] Окрашивание", "titleKk": "[DEV demo] Шаш бояу", "titleEn": "[DEV demo] Colouring",
     "priceType": "from", "priceFromTenge": 12000, "durationMinutes": 120, "bufferMinutes": 15, "active": True},
)
SPECIALISTS = ("[DEV demo] Алия", "[DEV demo] Мадина")
# UI E2E: the Business and Pro fixture accounts of the device fixtures get a salon and a specialist of their own.
QA_SALON = "[DEV demo] Beauty QA Salon"
QA_SPECIALIST = "[DEV demo] Ерлан"


def expect(condition, message):
    if not condition:
        raise SystemExit("DEMO_FAILED " + message)


def request_once(method, path, token=None, body=None, key=None):
    headers = {"Accept": "application/json"}
    if token: headers["Authorization"] = "Bearer " + token
    if key: headers["Idempotency-Key"] = key
    data = None
    if body is not None:
        data = json.dumps(body).encode(); headers["Content-Type"] = "application/json"
    request = urllib.request.Request(BEAUTY + path, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=240) as response:
            status, raw = response.status, response.read()
    except urllib.error.HTTPError as error:
        status, raw = error.code, error.read()
    return status, (json.loads(raw) if raw[:1] in (b"{", b"[") else None)


def call(method, path, token=None, body=None, key=None):
    """While the free DEV flag service wakes, Beauty refuses before running anything, so the same request is safe to repeat."""
    for attempt in range(24):
        status, answer = request_once(method, path, token, body, key)
        code = answer.get("code") if isinstance(answer, dict) else None
        if code not in ("feature_disabled", "direction_unavailable") or attempt == 23:
            return status, answer
        time.sleep(5)


def ok(method, path, token=None, body=None, key=None, statuses=(200,)):
    status, answer = call(method, path, token, body, key)
    code = answer.get("code") if isinstance(answer, dict) else None
    expect(status in statuses, f"{method} {re.sub(r'[0-9a-f-]{36}', '{id}', path)} -> {status} {code}")
    return answer


def wait_ready():
    for _ in range(100):
        try:
            if call("GET", "/actuator/health/readiness")[0] == 200: return
        except OSError:
            pass
        time.sleep(3)
    expect(False, "Beauty never became ready")


def fake_sms(phone):
    status, body, _ = kc.http("GET", f"{kc.BASE}/zangar-test-sms/last?phone={urllib.parse.quote(phone)}",
                              headers={"Authorization": "Bearer " + kc.admin_token()})
    found = re.search(r"(\d{6})", json.loads(body)["text"]) if status == 200 else None
    return found.group(1) if found else None


def owner_tokens():
    status, users = kc.adm("GET", f"/users?search={OWNER_PREFIX}&max=20")
    expect(status == 200, f"user search {status}")
    mine = [u for u in users if u.get("username", "").startswith(OWNER_PREFIX)]
    expect(len(mine) <= 1, "more than one demo owner: refusing to guess")
    if mine:
        user = {"username": mine[0]["username"], "phone": mine[0]["attributes"]["phone_number"][0]}
    else:
        user = kc.create_user(OWNER_PREFIX, roles=("business",))  # Beauty does not grant the role itself (matrix B5)
    previous, before = kc.sms_code, fake_sms(user["phone"])

    def newest(phone, wait=5):
        code = None
        for _ in range(40):
            code = fake_sms(phone)
            if code and code != before: break
            time.sleep(0.5)
        expect(code, "no fake SMS for the demo owner")  # Identity may resend the still valid previous code
        return code

    kc.sms_code = newest
    try:
        return kc.tokens("zangar-business", user)
    finally:
        kc.sms_code = previous


def owner_token():
    return owner_tokens()["access_token"]


_control = {"token": None, "expires": 0}


def control_token():
    """One operator sign-in per run while its token lasts: a second one-time code right after the first is not accepted."""
    if _control["expires"] - time.time() < 30:
        token = dev_curated.control_token(kc)
        claims = token.split(".")[1]
        _control.update(token=token, expires=json.loads(base64.urlsafe_b64decode(claims + "=" * (-len(claims) % 4)))["exp"])
    return _control["token"]


def ensure_salon(owner, name=SALON):
    status, me = call("GET", "/api/v1/partner/me", owner)
    if status == 200:
        return me["id"]
    control = control_token()
    subject = kc.verify(owner)["sub"]
    return ok("POST", "/api/v1/control/partners", control, {
        "name": name, "city": "almaty", "addressText": "DEV demo, Алматы", "latitude": 43.238, "longitude": 76.889,
        "timezone": "Asia/Almaty", "memberSubject": subject}, statuses=(201,))["id"]


def ensure_catalog(owner):
    ok("PUT", "/api/v1/partner/schedule", owner,
       {"days": [{"weekday": day, "startTime": "09:00", "endTime": "21:00"} for day in range(1, 8)]}, statuses=(204,))
    have = {s["name"] for s in ok("GET", "/api/v1/partner/specialists", owner)}
    for name in SPECIALISTS:
        if name not in have:
            ok("POST", "/api/v1/partner/specialists", owner, {"name": name}, statuses=(200, 201))
    listed = ok("GET", "/api/v1/partner/services", owner)
    ids = []
    for service in SERVICES:
        found = [s for s in listed if service["titleRu"] in (s.get("title"), s.get("titleRu"))]
        ids.append(found[0]["id"] if found else
                   ok("POST", "/api/v1/partner/services", owner, service, statuses=(200, 201))["id"])
    return ids


def fixture_tokens():
    """Tokens of the existing Business and Pro DEV fixtures, with the DEV test code the device fixtures use."""
    import dev_device_fixtures as fixtures

    expect(fixtures.render_var("ZANGAR_ENV") == "dev", "DEV Identity only")
    code = fixtures.render_var("ZANGAR_OTP_TEST_CODE")
    previous = kc.sms_code
    kc.sms_code = lambda phone: code
    try:
        return [kc.tokens(client, {"username": name, "phone": phone})["access_token"] for client, name, phone in (
            ("zangar-business", "zangar-demo-business", fixtures.BUSINESS_PHONE),
            ("zangar-pro", "zangar-demo-pro", fixtures.PRO_PHONE))]
    finally:
        kc.sms_code = previous


def ensure_qa_fixtures(business=None, pro=None):
    if business is None:
        business, pro = fixture_tokens()
    salon = ensure_salon(business, QA_SALON)
    ensure_catalog(business)

    def specialists():
        return [s for s in ok("GET", "/api/v1/partner/specialists", business) if s["name"] == QA_SPECIALIST]

    found = specialists()
    specialist = found[0] if found else ok("POST", "/api/v1/partner/specialists", business,
                                           {"name": QA_SPECIALIST}, statuses=(201,))
    if not specialist["linked"]:
        invite = ok("POST", f"/api/v1/partner/specialists/{specialist['id']}/invite", business, statuses=(201,))
        ok("POST", "/api/v1/pro/invite/accept", pro, {"code": invite["code"]})
    linked = specialists()
    expect(linked and linked[0]["linked"], "the Pro fixture is not linked")
    return {"salon": salon, "specialist": specialist["id"]}


def free_slot(salon, service):
    today = datetime.datetime.now(ZONE).date()
    for ahead in range(1, 8):
        day = today + datetime.timedelta(days=ahead)
        slots = ok("GET", f"/api/v1/public/salons/{salon}/slots?serviceIds={service}&date={day}")
        free = [s["start"] for s in slots if s["available"]]
        if free:
            return free[0]
    expect(False, "no free slot in the next week")


def client_signin():
    """A new client with the scopes the Client app asks for: without them a booking carries no name or phone."""
    plain = kc.auth_url

    def scoped(client, challenge, redirect=None, **options):
        options["extra"] = {"scope": "openid zangar-profile zangar-phone"}
        return plain(client, challenge, redirect, **options)

    kc.auth_url = scoped
    try:
        return ds.signin("zangar-client")
    finally:
        kc.auth_url = plain


def check_block(client, service, salon, booked):
    """A blocked client starts nothing new but still reads and cancels. Always leaves the client unblocked."""
    control = control_token()
    subject = kc.verify(client)["sub"]
    slot = free_slot(salon, service)
    body = {"serviceId": service, "slotStart": slot}

    def refused(path, payload, key=None):
        status, answer = call("POST", path, client, payload, key)
        got = (status, (answer or {}).get("code"))
        expect(got == (403, "account_blocked"), f"a blocked client got {got}")

    ok("POST", f"/api/v1/control/clients/{subject}/block", control, {"reason": "DEV check"})
    try:
        refused("/api/v1/consumer/appointments", body, str(uuid.uuid4()))
        refused(f"/api/v1/consumer/appointments/{booked}/reschedule", {"slotStart": slot})
        ok("GET", f"/api/v1/consumer/appointments/{booked}", client)
        listed = ok("GET", "/api/v1/control/clients/blocked?size=100", control)
        expect(subject in [item["subject"] for item in listed["items"]], "the blocked list misses the client")
        ok("POST", f"/api/v1/consumer/appointments/{booked}/cancel", client, {"reason": "DEV check"})
    finally:
        ok("POST", f"/api/v1/control/clients/{subject}/unblock", control, statuses=(204,))
        # Best effort: a check that failed before its cancel must not leave the booking behind.
        call("POST", f"/api/v1/consumer/appointments/{booked}/cancel", client, {"reason": "DEV check"})
    again = ok("POST", "/api/v1/consumer/appointments", client, body, str(uuid.uuid4()), statuses=(201,))
    ok("POST", f"/api/v1/consumer/appointments/{again['id']}/cancel", client, {"reason": "DEV check"})
    print("DEMO_BLOCK", json.dumps({"refused": ["book", "reschedule"], "cancelWhileBlocked": True,
                                    "bookedAfterUnblock": True}))


def check_booking(salon, service, owner):
    phone, tokens = client_signin()
    client = tokens["access_token"]
    try:
        key = str(uuid.uuid4())
        body = {"serviceId": service, "slotStart": free_slot(salon, service)}
        booked = ok("POST", "/api/v1/consumer/appointments", client, body, key, statuses=(201,))
        again = ok("POST", "/api/v1/consumer/appointments", client, body, key, statuses=(201,))
        expect(again["id"] == booked["id"], "the same key created a second booking")
        seen = ok("GET", f"/api/v1/partner/appointments/{booked['id']}", owner)
        expect(phone not in json.dumps(seen), "the salon must not receive the client's full phone")
        confirmed = ok("POST", f"/api/v1/partner/appointments/{booked['id']}/confirm", owner)
        cancelled = ok("POST", f"/api/v1/consumer/appointments/{booked['id']}/cancel", client, {"reason": "DEV check"})
        expect(seen.get("clientPhoneMasked"), "the salon did not receive the client's masked phone")
        if os.environ.get("BEAUTY_CHECK_BLOCK") == "1":
            second = ok("POST", "/api/v1/consumer/appointments", client,
                        {"serviceId": service, "slotStart": free_slot(salon, service)}, str(uuid.uuid4()),
                        statuses=(201,))
            check_block(client, service, salon, second["id"])
        return {"booking": booked["id"], "statuses": [booked["status"], confirmed["status"], cancelled["status"]],
                "phoneMasked": True}
    finally:
        delete_client(phone)


def delete_client(phone):
    status, users = kc.adm("GET", "/users?" + urllib.parse.urlencode({"q": f"phone_number:{phone}"}))
    if status == 200:
        for user in users:
            kc.delete_user(user)


def main():
    expect(kc.REALM == "zangar-dev", "DEV realm only")
    ds._install_header_and_tolerant_admin()  # the DEV admin API needs the edge secret
    wait_ready()
    session = owner_tokens()
    owner = session["access_token"]
    salon = ensure_salon(owner)
    services = ensure_catalog(owner)
    public = ok("GET", "/api/v1/public/salons?city=almaty")
    expect(salon in json.dumps(public), "the demo salon is not in the public catalogue")
    if os.environ.get("BEAUTY_DELETION") == "1":  # alone: one sign-in more, not the whole walk (shared SMS budget)
        print("DEMO_DELETION", json.dumps(beauty_demo_deletion.run(sys.modules[__name__], session, salon, services[0])))
        return
    if os.environ.get("BEAUTY_STATES") == "1":  # alone, like the deletion check: three fixture sign-ins more
        seeded = beauty_demo_states.run(sys.modules[__name__])
        print("DEMO_STATES", json.dumps(seeded))
        expect(not seeded["missing"], "a state is missing, see DEMO_STATES")
        return
    print("DEMO_RESULT", json.dumps({"salon": salon, "services": services, **check_booking(salon, services[0], owner)}))
    print("DEMO_QA_FIXTURES", json.dumps(ensure_qa_fixtures()))
    promo = beauty_demo_promo.run(sys.modules[__name__], os.environ["FLAGS_URL"].rstrip("/"),
                                  control_token(), owner, salon, services[0])
    print("DEMO_PROMO", json.dumps(promo))
    if os.environ.get("BEAUTY_SCENARIOS") == "1":
        results = beauty_demo_scenarios.run(sys.modules[__name__], session, salon, services)
        print("DEMO_SCENARIOS", json.dumps(results))
        expect(all(value == "ok" for value in results.values()), "a scenario failed, see DEMO_SCENARIOS")


if __name__ == "__main__":
    main()
