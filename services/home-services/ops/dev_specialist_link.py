"""DEV-only verification of Control specialist linking (API 1.24.0, PR #163). Idempotent, synthetic data only.

Flow: the fixture partner already exists (run home-services-dev-device-fixtures first). Business creates a new
specialist WITHOUT an account; Control lists partners/teams through the new endpoints and links a second synthetic
Pro subject (`zangar-demo-pro-link`, separate fixture phone) with PUT .../account (repeating the same link is safe,
a different subject is refused, Business itself is refused). Then a Client order on a fixture offer is confirmed by
Business, assigned to the specialist, and must appear in that Pro account's jobs and in Control booking events.
Run after the Home Services image containing the linking endpoints is deployed to DEV. Prints no secrets and no
token subjects; the OTP code is read from the Render environment by dev_device_fixtures and never printed."""
import datetime as dt
import json
import os
import secrets
import subprocess

import dev_device_fixtures as df
import dev_smoke as sm

PRO2_NAME = "zangar-demo-pro-link"
PRO2_PHONE = "+77019990005"  # synthetic, matches the +7701999#### test-number shape
SPECIALIST_NAME = "Линк Специалист DEV"
PARTNER_NAME = "Мастерская «Дом в порядке» · DEV"
MARK = "[link-demo]"


def ensure_pro2_number():
    """Adds the second Pro fixture phone to the DEV OTP test allowlist (and redeploys Identity if it changed)."""
    existing = df.render_var("ZANGAR_OTP_TEST_NUMBERS")
    numbers = set(existing.split(","))
    if PRO2_PHONE not in numbers:
        assert len(numbers) < 10, "DEV OTP test allowlist is full"
        subprocess.run(
            ["python", "platform/identity/scripts/render_env.py", "put", "ZANGAR_OTP_TEST_NUMBERS"],
            input=",".join(sorted(numbers | {PRO2_PHONE})), text=True, check=True,
        )
        print("Added the link-check Pro number to the DEV allowlist")
        df.deploy_identity()


def main():
    assert sm.kc.REALM == "zangar-dev" and sm.HS == "https://zangar-dev-home-services.onrender.com"
    sm.ds._install_header_and_tolerant_admin()
    assert sm.call("GET", "/actuator/health/readiness", timeout=120)[0] == 200, "Home Services DEV not ready"
    code = df.configure_test_phones()
    ensure_pro2_number()
    sm.kc.sms_code = lambda phone: code

    business_id = df.phone_account("zangar-demo-business", df.BUSINESS_PHONE, "business", "Мадина", "Сейтова")
    pro2_id = df.phone_account(PRO2_NAME, PRO2_PHONE, "pro", "Линк", "Тест")
    operator_id = df.phone_account(df.OPERATOR, df.CONTROL_PHONE, "control", "Дана", "Алимова")
    # The DEV client account predates the fixture accounts (different username), so it is used as-is via its
    # phone login below instead of df.phone_account, which asserts the reserved phone is unused by that name.

    def tok(client, name, phone):
        return sm.kc.tokens(client, {"username": name, "phone": phone})["access_token"]

    business = tok("zangar-business", "zangar-demo-business", df.BUSINESS_PHONE)
    pro2 = tok("zangar-pro", PRO2_NAME, PRO2_PHONE)
    client = tok("zangar-client", "zangar-demo-client", df.CLIENT_PHONE)
    control = tok("zangar-control", df.OPERATOR, df.CONTROL_PHONE)
    assert sm.kc.verify(business)["sub"] == business_id
    assert sm.kc.verify(pro2)["sub"] == pro2_id
    assert sm.kc.verify(client)["sub"] not in {business_id, pro2_id, operator_id}
    assert sm.kc.verify(control, audience="zangar-control-api")["sub"] == operator_id

    def call(method, path, token, data=None, *, statuses=(200,), key=None):
        status, response = sm.call(method, "/api/v1" + path, token, data, key)
        assert status in statuses, f"{method} {path}: HTTP {status}"
        return response

    # Partner through the new Control list endpoint; the fixture partner must already exist.
    partners = call("GET", "/control/partners", control)
    found = [row["id"] for row in partners if row.get("name") == PARTNER_NAME]
    assert len(found) == 1, "fixture partner not found: run home-services-dev-device-fixtures first"
    partner_id = found[0]

    def team_row(spec_id):
        rows = call("GET", f"/control/partners/{partner_id}/specialists", control)
        rows = [row for row in rows if row["id"] == spec_id]
        assert len(rows) == 1, "specialist missing from the Control team list"
        return rows[0]

    # Business creates the specialist without an account (unless a previous run already did).
    mine = [row["id"] for row in call("GET", "/partner/specialists", business) if row["name"] == SPECIALIST_NAME]
    if mine:
        spec_id = mine[0]
    else:
        spec_id = call("POST", "/partner/specialists", business, {"name": SPECIALIST_NAME}, statuses=(201,))["id"]
    row = team_row(spec_id)
    was_unlinked = not row["linked"]
    if was_unlinked:
        assert "subject" not in row, "unlinked specialist must not expose a subject"
        assert sm.call("GET", "/api/v1/pro/jobs", pro2)[0] == 403, "Pro without a linked specialist must be refused"
    else:
        assert row.get("subject") == pro2_id, "specialist is linked to a different Pro account"

    # Business must not link itself; Control links idempotently; a different subject is refused.
    account = f"/control/partners/{partner_id}/specialists/{spec_id}/account"
    assert sm.call("PUT", f"/api/v1{account}", business, {"memberSubject": pro2_id})[0] == 403, "Business must not link specialists"
    for _ in range(2):
        linked = call("PUT", account, control, {"memberSubject": pro2_id})
        assert linked["id"] == spec_id and linked["linked"] is True, "link did not take effect"
    status, refused = sm.call("PUT", f"/api/v1{account}", control, {"memberSubject": "different-pro-subject"})
    assert status == 409 and refused.get("code") == "specialist_already_linked", f"replacement must be refused: {status} {refused}"
    row = team_row(spec_id)
    assert row["linked"] is True and row.get("subject") == pro2_id, "Control team list does not show the link"
    biz_row = [r for r in call("GET", "/partner/specialists", business) if r["id"] == spec_id][0]
    assert biz_row["linked"] is True, "Business-side specialist list does not show the link"

    # A Client order on a fixture offer: Business confirms and assigns it to the linked specialist.
    offers = [o for o in call("GET", "/partner/services", business) if str(o.get("title", "")).endswith(" · DEV")]
    assert offers, "no fixture offer: run home-services-dev-device-fixtures first"
    offer_id = offers[0]["id"]

    def free_slot(days):
        day = (dt.datetime.now(sm.ZONE) + dt.timedelta(days=days)).date()
        free = [r["start"] for r in call("GET", f"/services/{offer_id}/slots?date={day}", client) if r["available"]]
        assert free, f"no free slot on {day}"
        return free[0]

    order = next((o for o in call("GET", "/booking-requests", client) if MARK in (o.get("note") or "")), None)
    if order is None:
        order = call("POST", "/booking-requests", client, {
            "serviceId": offer_id, "slot": free_slot(6),
            "street": "Учебный проезд, 12 (тестовый адрес)", "apartment": "41",
            "note": MARK + " проверка привязки специалиста",
        }, statuses=(201,), key="link-demo-" + secrets.token_hex(8))
    job = order["id"]
    if order["status"] == "pending":
        call("POST", f"/partner/booking-requests/{job}/confirm", business)
    assigned = [j for j in call("GET", "/pro/jobs", pro2) if j["id"] == job]
    if not assigned:
        try:
            call("POST", f"/partner/booking-requests/{job}/assign", business, {"specialistId": spec_id})
        except AssertionError:
            call("POST", f"/booking-requests/{job}/reschedule", client, {"slot": free_slot(7)})
            call("POST", f"/partner/booking-requests/{job}/assign", business, {"specialistId": spec_id})
    assigned = [j for j in call("GET", "/pro/jobs", pro2) if j["id"] == job]
    assert assigned, "the assigned job is not visible to the linked Pro account"
    events = call("GET", f"/control/booking-requests/{job}/events", control)
    dumped = json.dumps(events, ensure_ascii=False)
    assert "assign" in dumped.lower() or spec_id in dumped, "Control booking events do not show the assignment"

    print("DEV_SPECIALIST_LINK_RESULT " + json.dumps({
        "verified": True, "partner": PARTNER_NAME, "specialist": SPECIALIST_NAME,
        "wasUnlinked": was_unlinked, "idempotentRelink": True, "replacementRefused": True,
        "businessLinkRefused": True, "orderNumber": order.get("orderNumber"), "jobId": job,
        "proJobVisible": True, "controlEvents": len(events),
    }, ensure_ascii=False))


if __name__ == "__main__":
    main()
