"""DEV-only synthetic data for the Pro screen captures. Idempotent, public APIs only (no SQL, no DELETE).

- two extra master accounts on reserved test numbers: one linked to a specialist with no orders, notifications or
  reviews (+77019990006), one with the Pro role and no specialist (+77019990007);
- for the fixture master: an order for today in «accepted», and an order in progress whose estimate waits for the client.
Run after home-services-dev-device-fixtures. A new test number redeploys DEV Identity. Prints no secrets."""
import datetime as dt
import json
import secrets
import subprocess

import dev_device_fixtures as df
import dev_smoke as sm

ACCOUNTS = {"empty": ("zangar-demo-pro-empty", "+77019990006"), "unlinked": ("zangar-demo-pro-unlinked", "+77019990007")}
EMPTY_SPECIALIST = "Новый Мастер DEV"
CLOSED = ("completed", "cancelled", "declined")
TODAY_MARK = "[pro-demo:today:{}]"
ESTIMATE_MARK = "[pro-demo:estimate-pending]"
CANCELLED_MARK = "[pro-demo:cancelled]"


def open_order(rows, mark):
    """The order of an earlier run that can still be used; a closed one is never reused."""
    return next((r for r in rows if mark in (r.get("note") or "") and r["status"] not in CLOSED), None)


def marked(rows, mark):
    return next((r for r in rows if mark in (r.get("note") or "")), None)


def ensure_numbers():
    numbers = set(df.render_var("ZANGAR_OTP_TEST_NUMBERS").split(","))
    wanted = numbers | {phone for _, phone in ACCOUNTS.values()}
    if wanted != numbers:
        assert len(wanted) <= 10, "DEV OTP test allowlist is full"
        subprocess.run(["python", "platform/identity/scripts/render_env.py", "put", "ZANGAR_OTP_TEST_NUMBERS"],
                       input=",".join(sorted(wanted)), text=True, check=True)
        print("Added the Pro capture numbers to the DEV allowlist")
        df.deploy_identity()


def main():
    assert sm.kc.REALM == "zangar-dev" and sm.HS == "https://zangar-dev-home-services.onrender.com"
    sm.ds._install_header_and_tolerant_admin()
    assert sm.call("GET", "/actuator/health/readiness", timeout=120)[0] == 200, "Home Services DEV not ready"
    code = df.configure_test_phones()
    ensure_numbers()
    sm.kc.sms_code = lambda phone: code

    def tok(client, name, phone):
        return sm.kc.tokens(client, {"username": name, "phone": phone})["access_token"]

    def call(method, path, token, data=None, *, statuses=(200,), key=None):
        status, response = sm.call(method, "/api/v1" + path, token, data, key)
        assert status in statuses, f"{method} {path}: HTTP {status}"
        return response

    business = tok("zangar-business", "zangar-demo-business", df.BUSINESS_PHONE)
    pro = tok("zangar-pro", "zangar-demo-pro", df.PRO_PHONE)
    client = tok("zangar-client", "zangar-demo-client", df.CLIENT_PHONE)

    # --- the extra masters ---------------------------------------------------------------------------------------
    ids = {k: df.phone_account(name, phone, "pro", "Новый" if k == "empty" else "Без", "Мастер") for k, (name, phone) in ACCOUNTS.items()}
    team = {row["name"]: row for row in call("GET", "/partner/specialists", business)}
    assert df.SPECIALIST_NAME in team, "run home-services-dev-device-fixtures first"
    empty = team.get(EMPTY_SPECIALIST) or call("POST", "/partner/specialists", business, {"name": EMPTY_SPECIALIST}, statuses=(201,))
    if not empty["linked"]:
        control = tok("zangar-control", df.OPERATOR, df.CONTROL_PHONE)
        partner = [p["id"] for p in call("GET", "/control/partners", control) if p.get("name") == "Мастерская «Дом в порядке» · DEV"]
        assert len(partner) == 1, "fixture partner not found"
        call("PUT", f"/control/partners/{partner[0]}/specialists/{empty['id']}/account", control, {"memberSubject": ids["empty"]})

    # --- the fixture master's orders -----------------------------------------------------------------------------
    specialist = team[df.SPECIALIST_NAME]["id"]
    offers = {row["title"]: row for row in call("GET", "/partner/services", business)}
    title, _, price, _ = df.OFFERS[0]
    offer = offers[title + " · DEV"]["id"]
    rows = call("GET", "/booking-requests", client)
    today = dt.datetime.now(sm.ZONE).date()

    def assigned_order(mark, day):
        """A new order of that day on the first free slot the master can take; None when the day has none left."""
        free = [r["start"] for r in call("GET", f"/services/{offer}/slots?date={day}", client) if r["available"]]
        for slot in free:
            order = call("POST", "/booking-requests", client, {
                "serviceId": offer, "slot": slot, "street": "Учебный проезд, 12 (тестовый адрес)", "apartment": "50",
                "note": mark + " тестовый заказ", "latitude": 43.2389, "longitude": 76.8897,
            }, statuses=(201,), key="pro-demo-" + secrets.token_hex(8))
            call("POST", f"/partner/booking-requests/{order['id']}/confirm", business)
            status, response = sm.call("POST", f"/api/v1/partner/booking-requests/{order['id']}/assign", business, {"specialistId": specialist})
            if status == 200:
                return {**order, "status": response["status"]}
            assert status == 409, f"assign: HTTP {status}"
            call("POST", f"/booking-requests/{order['id']}/cancel", client, {"reason": "Тестовые данные: мастер занят"}, statuses=(200, 204))
        return None

    def advance(order, steps):
        status = order["status"]
        while status in df.NEXT_JOB_ACTION and status in steps:
            status = call("POST", f"/pro/jobs/{order['id']}/{df.NEXT_JOB_ACTION[status]}", pro)["status"]
        return status

    out = {"accounts": {k: phone for k, (_, phone) in ACCOUNTS.items()}}
    mark = TODAY_MARK.format(today)
    order = open_order(rows, mark) or assigned_order(mark, today)
    if order:
        out["today"] = {"number": order.get("orderNumber"), "status": advance(order, ("assigned",))}
    else:
        out["today"] = "no free slot left today"
    # Made once: a later run must not put another job «in progress» in front of today's one.
    if not marked(rows, ESTIMATE_MARK):
        order = assigned_order(ESTIMATE_MARK, today + dt.timedelta(days=8))
        assert order, "no free slot for the estimate order"
        status = advance(order, ("assigned", "accepted", "en_route", "arrived"))
        call("POST", f"/pro/jobs/{order['id']}/estimates", pro, {"kind": "estimate", "title": title, "amountTenge": price}, statuses=(200, 201))
        out["estimatePending"] = {"number": order.get("orderNumber"), "status": status}
    # A cancelled order the master was assigned to: one cancelled before assignment never shows in Pro.
    order = marked(rows, CANCELLED_MARK)
    if not order:
        order = assigned_order(CANCELLED_MARK, today + dt.timedelta(days=9))
        assert order, "no free slot for the cancelled order"
    if order["status"] != "cancelled":
        call("POST", f"/booking-requests/{order['id']}/cancel", client, {"reason": "Тестовая отмена: планы изменились"}, statuses=(200, 204))
    out["cancelled"] = order.get("orderNumber")

    photos = {}
    for job in call("GET", "/pro/jobs", pro):
        if any(r["id"] == job["id"] for r in rows):
            kinds = [p.get("kind") for p in call("GET", f"/booking-requests/{job['id']}/photos", client)]
            photos[job["id"]] = len(kinds)
        print("DEV_PRO_JOB", job.get("orderNumber"), job["status"], job["slot"][:10], "photos=%s" % photos.get(job["id"], "?"))
    print("DEV_PRO_DATA " + json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
