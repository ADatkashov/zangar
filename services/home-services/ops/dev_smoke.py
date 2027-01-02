"""REAL end-to-end smoke of Home Services on DEV (Render Free + Neon Free + shared Keycloak). Not mocked.
Flow: consumer A (phone OTP, fake SMS) -> catalog + slots (Asia/Almaty) -> POST booking (pending) -> same Idempotency-Key again (no duplicate)
-> consumer B on the same slot (409 slot_taken) -> partner (admin-provisioned `business` user, onboarded by the DEV Control fixture operator, ADR-016) confirms
-> consumer A sees `confirmed`. Also: 401 without a token, 403 for a consumer on partner endpoints, 409 on a repeated decision.
Prints one DEV_HS_SMOKE_RESULT json line. Users created here are deleted at the end; the fixture operator is not (it must
exist and hold the grant: device fixtures + operator grant).
Env: SID RENDER_API_KEY HS_URL KC_URL KC_REALM=zangar-dev KC_ADMIN_USER KC_ADMIN_PASSWORD DEV_EDGE_SECRET (as in the Identity DEV smoke)."""
import uuid
import datetime as dt, json, os, secrets, sys, time, urllib.error, urllib.request
from zoneinfo import ZoneInfo

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "..", "platform", "identity", "tests"))
import kc  # noqa: E402
import dev_curated  # noqa: E402  (same directory as this script)
import dev_marketing  # noqa: E402
import dev_realtime  # noqa: E402
import dev_smoke_orders  # noqa: E402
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


def put_object(url, data, content_type):
    """HTTP PUT to the presigned URL: no Authorization header, the URL is the credential (never printed)."""
    req = urllib.request.Request(url, data=data, method="PUT", headers={"Content-Type": content_type})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code


def synthetic_jpeg():
    """A structurally valid JPEG without metadata, so the server's cleaning keeps it byte for byte."""
    jfif = b"\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00"
    scan = secrets.token_bytes(300).replace(b"\xff", b"\x00")  # no 0xFF: nothing that reads as a marker
    return b"\xff\xd8" + jfif + b"\xff\xda\x00\x02" + scan + b"\xff\xd9"


def photo_round_trip(jid, pro_token, consumer_token, partner_token, reservation, jpeg):
    """Real object storage round trip: unconfirmed is hidden, wrong content is refused, right content is confirmed, then read back."""
    pid = reservation["photo"]["id"]
    s, r = call("POST", f"/api/v1/pro/jobs/{jid}/photos/{pid}/confirm", pro_token)
    expect(s == 409 and r["code"] == "not_uploaded", f"confirm before upload must be refused {s} {r}")
    expect(call("GET", f"/api/v1/booking-requests/{jid}/photos", consumer_token)[1] == [], "an unconfirmed photo must be hidden from the customer")
    expect(put_object(reservation["uploadUrl"], jpeg, "image/jpeg") in (200, 201, 204), "PUT to the presigned URL failed")
    s, r = call("POST", f"/api/v1/pro/jobs/{jid}/photos/{pid}/confirm", pro_token)
    expect(s == 200 and r["status"] == "uploaded", f"confirm after upload {s} {r}")
    s, lst = call("GET", f"/api/v1/booking-requests/{jid}/photos", consumer_token); expect(s == 200 and len(lst) == 1, f"customer list {s} {lst}")
    s, lst = call("GET", f"/api/v1/partner/booking-requests/{jid}/photos", partner_token); expect(s == 200 and len(lst) == 1, f"partner list {s} {lst}")
    s, v = call("GET", f"/api/v1/booking-requests/{jid}/photos/{pid}/view", consumer_token); expect(s == 200 and v["url"], f"view url {s}")
    with urllib.request.urlopen(v["url"], timeout=120) as r:
        expect(r.read() == jpeg, "bytes read back differ from the bytes uploaded")
    # content that is not an image must never be confirmed, even when the declared type says so
    html = b"<html>not an image</html>" + secrets.token_bytes(20)
    s, bad = call("POST", f"/api/v1/pro/jobs/{jid}/photos", pro_token, {"kind": "evidence", "contentType": "image/jpeg", "sizeBytes": len(html)}); expect(s == 201, f"second reservation {s} {bad}")
    expect(put_object(bad["uploadUrl"], html, "image/jpeg") in (200, 201, 204), "PUT of the fake image failed")
    s, r = call("POST", f"/api/v1/pro/jobs/{jid}/photos/{bad['photo']['id']}/confirm", pro_token)
    expect(s == 409 and r["code"] == "not_uploaded", f"a non-image must be refused {s} {r}")
    step("photo_storage", uploaded=1, refused_non_image=True, readback="identical")


def account_deletion_refused_with_active_order(token):
    s, r = call("POST", "/api/v1/me/account-deletion", token, {"confirm": True})
    expect(s == 409 and r["code"] == "active_orders", f"deletion with an active order must be refused {s} {r}")
    step("account_deletion_active_orders", refused=409)


def client_account(token, reviewed_order, other_token):
    """Profile phone, own reviews, avatar in real storage and a deletion request that is cancelled again."""
    s, pr = call("GET", "/api/v1/me/profile", token); expect(s == 200 and pr["phone"], f"verified phone on the profile {s}")
    s, rv = call("GET", "/api/v1/me/reviews", token); expect(s == 200 and any(x["orderId"] == reviewed_order and x["rating"] == 5 for x in rv["items"]), f"own reviews {s} {rv}")
    s, rv = call("GET", "/api/v1/me/reviews", other_token); expect(s == 200 and rv["items"] == [], f"another user must not see the review {s}")

    jpeg = synthetic_jpeg()
    s, up = call("POST", "/api/v1/me/profile/avatar", token, {"contentType": "image/jpeg", "sizeBytes": len(jpeg)})
    if s == 503 and os.environ.get("HS_EXPECT_PHOTOS") != "1":
        step("avatar", storage="not_configured")
    else:
        expect(s == 201, f"avatar reservation {s} {up}")
        path = f"/api/v1/me/profile/avatar/{up['id']}/confirm"
        s, r = call("POST", path, token); expect(s == 409 and r["code"] == "not_uploaded", f"confirm before upload {s} {r}")
        s, r = call("POST", path, other_token); expect(s == 404, f"another user must not confirm the avatar {s}")
        expect(put_object(up["uploadUrl"], jpeg, "image/jpeg") in (200, 201, 204), "PUT of the avatar failed")
        s, pr = call("POST", path, token); expect(s == 200 and pr["avatarUrl"], f"avatar confirm {s}")
        with urllib.request.urlopen(pr["avatarUrl"], timeout=120) as response:
            expect(response.read() == jpeg, "avatar bytes read back differ")
        s, _ = call("DELETE", "/api/v1/me/profile/avatar", token); expect(s == 204, f"avatar delete {s}")
        s, pr = call("GET", "/api/v1/me/profile", token); expect(s == 200 and pr["avatarUrl"] is None, f"avatar must be gone {s}")
        step("avatar", uploaded=True, readback="identical", removed=True)

    s, sessions = call("GET", "/api/v1/me/security/sessions", token)
    expect(s == 200 and any("zangar-client" in x["clients"] for x in sessions), f"sessions must name the app, not an internal id {s}")
    step("sessions", named=True)

    path = "/api/v1/me/account-deletion"
    s, r = call("GET", path, token); expect(s == 200 and r["status"] == "none", f"no request yet {s} {r}")
    s, r = call("POST", path, token, {"confirm": False}); expect(s == 400, f"unconfirmed request must be refused {s}")
    s, first = call("POST", path, token, {"confirm": True}); expect(s == 200 and first["status"] == "pending" and first["scheduledFor"], f"request {s} {first}")
    s, again = call("POST", path, token, {"confirm": True}); expect(s == 200 and again == first, f"repeat must keep the dates {s} {again}")
    s, r = call("GET", path, other_token); expect(s == 200 and r["status"] == "none", f"another user has no request {s} {r}")
    s, _ = call("GET", "/api/v1/me/profile", token); expect(s == 200, f"the account keeps working while pending {s}")
    s, r = call("DELETE", path, token); expect(s == 200 and r["status"] == "none", f"cancel {s} {r}")
    s, r = call("GET", path, token); expect(s == 200 and r["status"] == "none", f"cancelled request {s} {r}")
    step("account_deletion", requested=True, repeated_kept_dates=True, cancelled=True)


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

    # The consumer catalog is public in guest mode; authentication is enforced on partner routes instead.
    expect(call("GET", "/api/v1/partner/booking-requests")[0] == 401, "no token on partner API must be 401")

    # --- identities -------------------------------------------------------------------------------------------------
    phoneA, tokA = ds.signin("zangar-client"); a = tokA["access_token"]
    phoneB, tokB = ds.signin("zangar-client"); b = tokB["access_token"]
    partner = kc.create_user("hs-partner", roles=("business",))
    p = kc.tokens("zangar-business", partner)["access_token"]
    claims = kc.verify(p)
    c = dev_curated.control_token(kc)   # permitted operator: the persistent fixture account, never deleted here
    unassigned = kc.create_user("hs-control", roles=("control",))   # Control role but no operator row: must be refused
    pro = kc.create_user("hs-pro", roles=("pro",))
    created_users = [partner, unassigned, pro]
    my_offers = []   # IDs of the offers created by THIS run: the only ones deactivated at the end
    try:
        u = kc.tokens("zangar-control", unassigned)["access_token"]
        cclaims = kc.verify(c, audience="zangar-control-api")   # the Control token must carry the Control audience (ADR-008)
        expect("control" in (cclaims.get("roles") or []), "control token must hold the control role")
        s, _e = call("POST", "/api/v1/control/partners", a, {"name": "x", "memberSubject": "x"}); expect(s == 403, f"consumer token on control API must be 403, got {s}")
        s, _e = call("POST", "/api/v1/control/partners", p, {"name": "x", "memberSubject": "x"}); expect(s == 403, f"business token on control API must be 403, got {s}")
        step("identities", consumer_a=True, consumer_b=True, partner_role=claims.get("roles") or claims.get("realm_access"), azp=claims.get("azp"))

        # --- onboarding + catalog ------------------------------------------------------------------------------------
        rid = secrets.token_hex(3)
        s, body = call("POST", "/api/v1/control/partners", c, {"name": f"DEV smoke {rid}", "memberSubject": claims["sub"]})
        expect(s == 201, f"partner onboarding failed: {s} {body}")
        partner_id = body["id"]
        s, body = call("GET", "/api/v1/partner/services", a); expect(s == 403, f"consumer on partner endpoint must be 403, got {s}")
        offer = {"city": "almaty", "categoryId": "3f1c0001-0000-4000-8000-000000000003", "title": f"[DEV smoke] Cleaning {rid}", "summary": "Smoke test offer", "priceFrom": 15000,
                 "masterName": "Smoke Master", "included": ["Supplies"], "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60}
        s, svc = call("POST", "/api/v1/partner/services", p, offer); expect(s == 201, f"offer create {s} {svc}")
        sid = svc["id"]; my_offers.append(sid)
        s, cat = call("GET", "/api/v1/services?city=almaty", a)
        expect(s == 200 and any(x["id"] == sid for x in cat), "offer must be in the Almaty catalog")
        step("catalog", almaty_offers=len(cat), offer=sid)

        # Control saves a city under the runtime database role. The values are sent back unchanged.
        s, cities = call("GET", "/api/v1/control/cities", c); expect(s == 200, f"control cities {s} {cities}")
        almaty = next(x for x in cities if x["slug"] == "almaty")
        s, saved = call("PUT", "/api/v1/control/cities/almaty", c, {k: v for k, v in almaty.items() if k != "slug"})
        expect(s == 200 and saved == almaty, f"control city save {s} {saved}")
        step("control_city_save", city="almaty")

        # Availability requires an active specialist before the first slot query.
        pt = kc.tokens("zangar-pro", pro)["access_token"]; pc = kc.verify(pt)
        s, _e = call("GET", "/api/v1/pro/jobs", a); expect(s == 403, f"consumer on Pro API must be 403, got {s}")
        s, _e = call("GET", "/api/v1/pro/jobs", p); expect(s == 403, f"business token on Pro API must be 403, got {s}")
        s, sp = call("POST", f"/api/v1/control/partners/{partner_id}/specialists", c, {"name": f"Smoke Pro {rid}", "memberSubject": pc["sub"]})
        expect(s in (200, 201), f"specialist {s} {sp}")
        day = (dt.datetime.now(ZONE) + dt.timedelta(days=2)).date()
        s, slots = call("GET", f"/api/v1/services/{sid}/slots?date={day}", a)
        expect(s == 200 and len(slots) == 9 and all(x["available"] for x in slots), f"slots: {s} {slots}")
        first_dt = dt.datetime.fromisoformat(slots[0]["start"])
        expect(first_dt.utcoffset() == first_dt.astimezone(ZONE).utcoffset() and first_dt.hour == 9, "slots must be on the Asia/Almaty wall clock")
        slot = slots[3]["start"]
        step("slots", day=str(day), count=len(slots), first=slots[0]["start"])

        # --- consumer A creates, retries, B collides ----------------------------------------------------------------
        crew = dev_realtime.Crew(HS, call, {"client": a, "stranger": b, "business": p, "control": c, "unassigned": u, "pro": pt})
        step("realtime_connected", roles=sorted(crew.probes))
        key = "dev-" + secrets.token_hex(8)
        req = {"serviceId": sid, "slot": slot, "street": "Abay Ave 1", "apartment": "12"}
        s, first = call("POST", "/api/v1/booking-requests", a, req, key); expect(s == 201 and first["status"] == "pending", f"create {s} {first}")
        crew.created(first["id"])
        crew.operator_without_order_rights(first["id"])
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
        account_deletion_refused_with_active_order(a)

        # --- V3-V6: Pro lifecycle, estimates, photos, review, dispute, Control resolution ------------------------------
        s, asg = call("POST", f"/api/v1/partner/booking-requests/{first['id']}/assign", p, {"specialistId": sp["id"]}); expect(s == 200, f"assign {s} {asg}")
        jid = first["id"]
        crew.assigned(jid)
        s, jobs = call("GET", "/api/v1/pro/jobs", pt); expect(s == 200 and any(x["id"] == jid for x in jobs), f"Pro must see the assigned job: {s} {str(jobs)[:300]} assign={asg.get('status') if isinstance(asg, dict) else asg}")
        s, rv = call("POST", f"/api/v1/booking-requests/{jid}/review", a, {"rating": 5}); expect(s == 409 and rv["code"] == "invalid_state", f"review before completion {s} {rv}")
        for action, then in (("accept", None), ("depart", crew.on_the_way), ("arrive", crew.arrived)):
            s, jb = call("POST", f"/api/v1/pro/jobs/{jid}/{action}", pt); expect(s == 200, f"pro {action} {s} {jb}")
            if then: then(jid)
        jpeg = synthetic_jpeg()
        s, ph = call("POST", f"/api/v1/pro/jobs/{jid}/photos", pt, {"kind": "before", "contentType": "image/jpeg", "sizeBytes": len(jpeg)})
        photo_status = s
        expect(s in (200, 201, 503), f"photo upload request must succeed or be honestly refused (no storage), got {s} {ph}")
        if os.environ.get("HS_EXPECT_PHOTOS") == "1":
            expect(s == 201, f"object storage is expected to be enabled, got {s} {ph}")
        if s == 201:
            photo_round_trip(jid, pt, a, p, ph, jpeg)
        s, jb = call("POST", f"/api/v1/pro/jobs/{jid}/start", pt); expect(s == 200, f"start {s} {jb}")
        # An order without a fixed price is not completed until the customer approved the final amount.
        s, jb = call("POST", f"/api/v1/pro/jobs/{jid}/complete", pt); expect(s == 409 and jb["code"] == "estimate_required", f"complete without an estimate {s} {jb}")
        s, est = call("POST", f"/api/v1/pro/jobs/{jid}/estimates", pt, {"kind": "estimate", "title": "Smoke final amount", "amountTenge": 15000}); expect(s in (200, 201), f"estimate {s} {est}")
        s, ap = call("POST", f"/api/v1/booking-requests/{jid}/estimates/{est['id']}/approve", a); expect(s == 200 and ap["status"] == "approved", f"approve {s} {ap}")
        s, jb = call("POST", f"/api/v1/pro/jobs/{jid}/complete", pt); expect(s == 200, f"complete {s} {jb}")
        step("realtime", signals=crew.finished(jid), location="shared_en_route_only", stranger="nothing")
        step("pro_lifecycle", job=jid, estimate="approved", photo_request=photo_status)
        s, rv = call("POST", f"/api/v1/booking-requests/{jid}/review", a, {"rating": 5, "comment": "DEV smoke"}); expect(s in (200, 201) and rv["rating"] == 5, f"review {s} {rv}")
        s, rv2 = call("GET", f"/api/v1/partner/booking-requests/{jid}/review", p); expect(s == 200 and rv2["rating"] == 5, "partner must see the review")
        s, stats = call("GET", f"/api/v1/partner/specialists/{sp['id']}/stats", p)
        expect(s == 200 and stats.get("completedOrders", -1) >= 1 and stats.get("activeOrders") == 0
               and stats.get("publishedReviews") == 0 and stats.get("ratingAvg") is None,
               f"specialist stats after completion {s} {stats}")
        step("specialist_stats", completed=stats["completedOrders"], active=stats["activeOrders"], published=stats["publishedReviews"])
        s, cf = call("GET", f"/api/v1/booking-requests/{jid}/completion", a); expect(s == 404 and cf["code"] == "completion_not_confirmed", f"completion before confirmation {s} {cf}")
        # The Pro test user also holds the default `consumer` role, so the role check passes and the foreign request is simply not found.
        s, _ = call("POST", f"/api/v1/booking-requests/{jid}/confirm-completion", pt); expect(s in (403, 404), f"Pro must not confirm a customer's completion, got {s}")
        s, cf = call("GET", f"/api/v1/booking-requests/{jid}/completion", a); expect(s == 404 and cf["code"] == "completion_not_confirmed", f"Pro attempt must not confirm anything {s} {cf}")
        s, cf = call("POST", f"/api/v1/booking-requests/{jid}/confirm-completion", a); expect(s == 200 and cf["bookingId"] == jid, f"confirm completion {s} {cf}")
        s, cf2 = call("POST", f"/api/v1/booking-requests/{jid}/confirm-completion", a); expect(s == 200 and cf2["confirmedAt"] == cf["confirmedAt"], f"confirmation must be idempotent {s} {cf2}")
        s, cf3 = call("GET", f"/api/v1/booking-requests/{jid}/completion", a); expect(s == 200 and cf3["confirmedAt"] == cf["confirmedAt"], f"completion read {s} {cf3}")
        step("completion_confirmed", job=jid)
        s, dp = call("POST", f"/api/v1/booking-requests/{jid}/disputes", a, {"reason": "other", "description": "DEV smoke dispute"}); expect(s in (200, 201), f"dispute {s} {dp}")
        s, err = call("POST", f"/api/v1/booking-requests/{jid}/confirm-completion", a); expect(s == 409 and err["code"] == "dispute_open", f"confirmation must be refused while a report is open, got {s} {err}")
        s, dl = call("GET", "/api/v1/control/disputes", c); expect(s == 200 and any(x["id"] == dp["id"] for x in dl), "Control must list the dispute")
        s, rs = call("POST", f"/api/v1/control/disputes/{dp['id']}/resolve", c, {"outcome": "resolved", "resolution": "DEV smoke"}); expect(s == 200 and rs["status"] != dp["status"], f"resolve {s} {rs}")
        s, err = call("POST", f"/api/v1/control/disputes/{dp['id']}/resolve", c, {"outcome": "rejected", "resolution": "again"}); expect(s == 409, f"second resolution {s} {err}")
        step("review_dispute", review=5, dispute=rs["status"])
        tokens = {"client": a, "business": p, "pro": pt, "control": c}
        dev_smoke_orders.time_off(call, expect, p, a, sp["id"], sid, day + dt.timedelta(days=1))
        step("time_off", closed=True, reopened=True)
        for offset, action, amount in ((2, "complete", 20000), (3, "cancel", None)):
            s, free = call("GET", f"/api/v1/services/{sid}/slots?date={day + dt.timedelta(days=offset)}", a)
            expect(s == 200 and free, f"slots for the {action} order {s}")
            order = dev_smoke_orders.unfinished_dispute(call, expect, tokens, sp["id"], sid, free[0]["start"], action, amount)
            step("unfinished_dispute", order=order, company_estimate="rejected", operator=action)
        s, free = call("GET", f"/api/v1/services/{sid}/slots?date={day + dt.timedelta(days=4)}", a)
        expect(s == 200 and free, f"slots for the company dispute order {s}")
        order, payment = dev_smoke_orders.company_dispute_lifecycle(call, expect, tokens, sp["id"], sid, free[0]["start"], 22000)
        step("company_dispute_lifecycle", order=order, company_estimate="approved", company_dispute="rejected", payment=payment)
        if os.environ.get("HS_LEAVE_OPEN_DISPUTES") == "1":
            # The second customer owns them: the first one later asks to delete the account, which open orders would refuse.
            for offset in (5, 6):
                s, free = call("GET", f"/api/v1/services/{sid}/slots?date={day + dt.timedelta(days=offset)}", b)
                expect(s == 200 and free, f"slots for the open dispute order {s}")
                left = dev_smoke_orders.unfinished_dispute(call, expect, {**tokens, "client": b}, sp["id"], sid, free[0]["start"], None, None)
                step("open_dispute", offer=offer["title"], **left)
        s, nf = call("GET", "/api/v1/me/notifications", a); expect(s == 200 and nf["unread"] > 0 and nf["items"], f"customer must have notifications about the partner/Pro status changes {s} {nf}")
        expect(all("actorSubject" not in x for x in nf["items"]), "notifications must not expose actors")
        s, _ = call("POST", "/api/v1/me/notifications/read", a); expect(s == 204, f"mark read {s}")
        s, nf2 = call("GET", "/api/v1/me/notifications", a); expect(s == 200 and nf2["unread"] == 0 and all(x["read"] for x in nf2["items"]), f"read state must persist {s} {nf2}")
        step("notifications", items=len(nf["items"]))
        aid = str(uuid.uuid4())
        s, ad = call("PUT", f"/api/v1/me/addresses/{aid}", a, {"label": "DEV smoke", "street": "DEV smoke street 1", "apartment": "1"}); expect(s in (200, 201) and ad["id"] == aid, f"address put {s} {ad}")
        s, al = call("GET", "/api/v1/me/addresses", a); expect(s == 200 and any(x["id"] == aid for x in al), "address must be listed for its owner")
        s, al2 = call("GET", "/api/v1/me/addresses", pt); expect(s == 200 and all(x["id"] != aid for x in al2), "another user must not see the address")
        s, er = call("PUT", f"/api/v1/me/addresses/{aid}", pt, {"label": "x", "street": "takeover"}); expect(s == 404 and er["code"] == "address_not_found", f"foreign address id {s} {er}")
        s, _ = call("DELETE", f"/api/v1/me/addresses/{aid}", a); expect(s == 204, f"address delete {s}")
        s, al = call("GET", "/api/v1/me/addresses", a); expect(s == 200 and all(x["id"] != aid for x in al), "deleted address must be gone")
        step("addresses", id=aid)
        s, _ = call("PUT", "/api/v1/me/profile", a, {"displayName": "DEV smoke"}); expect(s == 200, f"profile put {s}")
        s, pr = call("GET", "/api/v1/me/profile", a); expect(s == 200 and pr["displayName"] == "DEV smoke", f"profile must persist {s} {pr}")
        s, pr2 = call("GET", "/api/v1/me/profile", pt); expect(s == 200 and pr2["displayName"] != "DEV smoke", "another user must not see the profile")
        step("profile")
        client_account(a, jid, b)
        sup = str(uuid.uuid4())
        s, sr = call("PUT", f"/api/v1/me/support-requests/{sup}", a, {"category": "app", "message": "DEV smoke question"}); expect(s == 201 and sr["status"] == "open", f"support create {s} {sr}")
        crew.support_opened()
        crew.close()
        s, sr2 = call("PUT", f"/api/v1/me/support-requests/{sup}", a, {"category": "app", "message": "DEV smoke question"}); expect(s == 200 and sr2["id"] == sup, f"support retry {s} {sr2}")
        s, er = call("PUT", f"/api/v1/me/support-requests/{sup}", pt, {"category": "app", "message": "takeover attempt"}); expect(s == 404, f"foreign support id {s} {er}")
        s, q = call("GET", "/api/v1/control/support-requests", c); expect(s == 200 and any(x["id"] == sup for x in q), f"control must see the open request {s}")
        s, _ = call("GET", "/api/v1/control/support-requests", a); expect(s == 403, f"consumer on control support API must be 403, got {s}")
        s, rp = call("POST", f"/api/v1/control/support-requests/{sup}/reply", c, {"reply": "DEV smoke answer"}); expect(s == 200 and rp["status"] == "answered", f"support reply {s} {rp}")
        s, er = call("POST", f"/api/v1/control/support-requests/{sup}/reply", c, {"reply": "again"}); expect(s == 409, f"second reply {s} {er}")
        s, mine = call("GET", "/api/v1/me/support-requests", a); expect(s == 200 and any(x["id"] == sup and x["reply"] == "DEV smoke answer" for x in mine), "customer must see the reply")
        step("support", id=sup)
        oid0 = my_offers[0] if my_offers else None
        expect(oid0 is not None, "service edit step needs the offer created earlier in this run")
        edit = {**{k: v for k, v in offer.items() if k != "city"}, "title": offer["title"] + " (edit)", "priceFrom": offer["priceFrom"] + 500}
        s, ed = call("PUT", f"/api/v1/partner/services/{oid0}", p, edit); expect(s == 200 and ed["priceFrom"] == edit["priceFrom"] and ed["active"] is True, f"partner service edit {s} {ed}")
        s, er = call("PUT", f"/api/v1/partner/services/{oid0}", a, edit); expect(s == 403, f"consumer must not edit a partner service, got {s}")
        s, off = call("POST", f"/api/v1/partner/services/{oid0}/deactivate", p); expect(s == 200 and off["active"] is False, f"deactivate {s} {off}")
        s, on = call("POST", f"/api/v1/partner/services/{oid0}/activate", p); expect(s == 200 and on["active"] is True, f"activate {s} {on}")
        step("service-edit", id=oid0)
        dev_marketing.run(call, step, {"client": a, "business": p, "pro": pt, "control": c}, sid, day)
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
