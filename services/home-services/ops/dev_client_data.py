"""DEV-only synthetic data for the Client screen captures. Idempotent, public APIs only (no SQL, no DELETE).

- a completed, confirmed, unpaid order (the payment choice step);
- an order whose estimate waits for the client's answer;
- +77019990008 on the OTP test allowlist: a client that never ordered;
- service photos (only for a fixture service without any: DEV cannot delete them), direct payment methods besides
  cash, and once a day one new order so the client has unread notifications.
The orders go to the link-check master, so the fixture Pro's «Today» is not touched. Run after
home-services-dev-specialist-link. A new test number redeploys DEV Identity. Prints no secrets."""
import datetime as dt
import json
import secrets
import subprocess
from pathlib import Path

import dev_device_fixtures as df
import dev_smoke as sm
import dev_specialist_link as link
from dev_pro_data import open_order

NEW_CLIENT_PHONE = "+77019990008"
PAY_MARK = "[client-demo:pay]"
ESTIMATE_MARK = "[client-demo:estimate]"
NOTIFY_MARK = "[client-demo:notify:{}]"
SEED = Path(__file__).resolve().parent / "seed"
GALLERY = {0: ("faucet-gallery-1.jpg", "faucet-gallery-2.jpg", "faucet-gallery-3.jpg"), 1: ("category-electrical.jpg",),
           2: ("category-plumbing.jpg",)}
MORE_METHODS = ("kaspi_qr", "card_pos")


def ensure_number():
    numbers = set(df.render_var("ZANGAR_OTP_TEST_NUMBERS").split(","))
    if NEW_CLIENT_PHONE not in numbers:
        assert len(numbers) < 10, "DEV OTP test allowlist is full"
        subprocess.run(["python", "platform/identity/scripts/render_env.py", "put", "ZANGAR_OTP_TEST_NUMBERS"],
                       input=",".join(sorted(numbers | {NEW_CLIENT_PHONE})), text=True, check=True)
        print("Added the empty-client number to the DEV allowlist")
        df.deploy_identity()


def with_methods(current):
    """The company's methods plus the missing test ones; None when nothing has to change. Never switches one off."""
    enabled = {m["kind"] for m in current if m["enabled"]}
    if set(MORE_METHODS) <= enabled:
        return None
    kept = [m for m in current if m["kind"] not in MORE_METHODS]
    return kept + [{"kind": kind, "enabled": True, "instructions": "Тестовые данные DEV, не платите по ним"} for kind in MORE_METHODS]


def add_photos(call, business, offers):
    for index, names in GALLERY.items():
        path = f"/partner/services/{offers[df.OFFERS[index][0] + ' · DEV']['id']}/gallery"
        if call("GET", path, business):
            continue
        for name in names:
            jpeg = (SEED / name).read_bytes()
            spec = {"contentType": "image/jpeg", "sizeBytes": len(jpeg)}
            upload = call("POST", path, business, spec)
            assert sm.put_object(upload["uploadUrl"], jpeg, "image/jpeg") in (200, 201, 204), "photo upload failed"
            call("POST", path + "/confirm", business, {**spec, "revision": upload["revision"]}, statuses=(200, 204))


def payable_order(rows, options):
    """A completed fixture order that can still be paid, whichever run made it."""
    return next((r for r in rows if r["status"] == "completed" and "-demo" in (r.get("note") or "") and options(r["id"])["payable"]), None)


def main():
    assert sm.kc.REALM == "zangar-dev" and sm.HS == "https://zangar-dev-home-services.onrender.com"
    sm.ds._install_header_and_tolerant_admin()
    assert sm.call("GET", "/actuator/health/readiness", timeout=120)[0] == 200, "Home Services DEV not ready"
    code = df.configure_test_phones()
    ensure_number()
    sm.kc.sms_code = lambda phone: code

    def tok(client, name, phone):
        return sm.kc.tokens(client, {"username": name, "phone": phone})["access_token"]

    def call(method, path, token, data=None, *, statuses=(200,), key=None):
        status, response = sm.call(method, "/api/v1" + path, token, data, key)
        assert status in statuses, f"{method} {path}: HTTP {status}"
        return response

    business = tok("zangar-business", "zangar-demo-business", df.BUSINESS_PHONE)
    pro = tok("zangar-pro", link.PRO2_NAME, link.PRO2_PHONE)
    client = tok("zangar-client", "zangar-demo-client", df.CLIENT_PHONE)

    specialist = [r["id"] for r in call("GET", "/partner/specialists", business) if r["name"] == link.SPECIALIST_NAME]
    assert len(specialist) == 1, "run home-services-dev-specialist-link first"
    offers = {row["title"]: row for row in call("GET", "/partner/services", business)}
    title, _, price, _ = df.OFFERS[1]
    offer = offers[title + " · DEV"]["id"]
    rows = call("GET", "/booking-requests", client)
    today = dt.datetime.now(sm.ZONE).date()

    def new_order(mark):
        """A new order, assigned to the link-check master, on the first slot of the coming days that master can take."""
        for days in range(2, 12):
            day = today + dt.timedelta(days=days)
            for slot in [r["start"] for r in call("GET", f"/services/{offer}/slots?date={day}", client) if r["available"]]:
                order = call("POST", "/booking-requests", client, {
                    "serviceId": offer, "slot": slot, "street": "Учебный проезд, 12 (тестовый адрес)", "apartment": "60",
                    "note": mark + " тестовый заказ", "latitude": 43.2389, "longitude": 76.8897,
                }, statuses=(201,), key="client-demo-" + secrets.token_hex(8))
                call("POST", f"/partner/booking-requests/{order['id']}/confirm", business)
                status, response = sm.call("POST", f"/api/v1/partner/booking-requests/{order['id']}/assign", business, {"specialistId": specialist[0]})
                if status == 200:
                    return {**order, "status": response["status"]}
                assert status == 409, f"assign: HTTP {status}"
                call("POST", f"/booking-requests/{order['id']}/cancel", client, {"reason": "Тестовые данные: мастер занят"}, statuses=(200, 204))
        raise AssertionError("no free slot for the link-check master")

    def advance(order, steps):
        status = order["status"]
        while status in df.NEXT_JOB_ACTION and status in steps:
            status = call("POST", f"/pro/jobs/{order['id']}/{df.NEXT_JOB_ACTION[status]}", pro)["status"]
        return status

    def propose(job):
        estimates = call("GET", f"/booking-requests/{job}/estimates", client)
        proposed = next((e for e in estimates if e.get("status") == "proposed"), None)
        return proposed or call("POST", f"/pro/jobs/{job}/estimates", pro, {"kind": "estimate", "title": title, "amountTenge": price}, statuses=(200, 201))

    def options(job):
        return call("GET", f"/me/orders/{job}/payment-options", client)

    add_photos(call, business, offers)
    methods = with_methods(call("GET", "/partner/payment-settings", business)["methods"])
    if methods:
        call("PUT", "/partner/payment-settings", business, {"methods": methods})
    if not any(NOTIFY_MARK.format(today) in (r.get("note") or "") for r in rows):
        new_order(NOTIFY_MARK.format(today))

    order = open_order(rows, ESTIMATE_MARK) or new_order(ESTIMATE_MARK)
    advance(order, ("assigned", "accepted", "en_route", "arrived"))
    propose(order["id"])
    out = {"estimatePending": order.get("orderNumber"), "emptyClient": NEW_CLIENT_PHONE}

    order = payable_order(rows, options)
    if not order:
        order = open_order(rows, PAY_MARK) or new_order(PAY_MARK)
        status = advance(order, ("assigned", "accepted", "en_route", "arrived"))
        if status == "in_progress":
            call("POST", f"/booking-requests/{order['id']}/estimates/{propose(order['id'])['id']}/approve", client)
            advance({**order, "status": status}, ("in_progress",))
        call("POST", f"/booking-requests/{order['id']}/confirm-completion", client)
    state = options(order["id"])
    assert state["payable"], f"the order cannot be paid: {state['blockedReason']}"
    out["payable"] = {"number": order.get("orderNumber"), "amountTenge": state["amountTenge"], "methods": len(state["methods"])}
    print("DEV_CLIENT_DATA " + json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
