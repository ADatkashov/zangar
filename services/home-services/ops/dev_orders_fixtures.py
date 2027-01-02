"""DEV-only synthetic orders for the Client "Мои заказы" check (screens 8-10). Idempotent: an order is identified by the marker in its note.

Creates, for the fixed DEV client phone only, one order per state through the existing public APIs (no SQL, no DELETE):
  awaiting_master, master_assigned, accepted, en_route, working = in progress (before photos + approved estimate), estimate_rejected (in progress, the
  client declined the estimate), completed_no_review (after photos + estimate),
  completed_reviewed (review with criteria and a review photo), cancelled (with a reason), and payment_ready - a completed,
  completion-confirmed order with an approved estimate and no payment yet, which is the only state where the Client can pay
  (the amount is the approved estimate total, so it must be > 0).
Also keeps what the Pro screens show: the fixture specialist's specialty and experience, and one support request of the master; publishes the fixture review.
Needs the existing DEV test-phone login (the code is read from the Render environment by dev_device_fixtures and never printed)."""
import datetime as dt
import json
import os
import secrets
import uuid
from pathlib import Path

import dev_device_fixtures as df
import dev_smoke as sm

HERE = Path(os.path.dirname(os.path.abspath(__file__)))
SEED = HERE / "seed"
ORDERS = [  # key, offer index in df.OFFERS, day offset
    ("awaiting_master", 0, 3), ("master_assigned", 1, 3), ("en_route", 2, 3), ("working", 0, 5),
    ("completed_no_review", 1, 4), ("completed_reviewed", 2, 4), ("cancelled", 0, 5),
    # The pay flow needs a completed order whose approved estimate makes the server-side amount > 0.
    ("payment_ready", 0, 6),
    # Urgent with a stored customer point: sorts first in the partner queue and exercises the
    # Business order map (kunde_maps_sdk) and the partner latitude/longitude fields.
    ("with_point", 0, 1),
    ("accepted", 1, 7), ("estimate_rejected", 2, 7),
]
MARK = "[orders-demo:{}]"
OPEN_KEYS = {"awaiting_master", "master_assigned", "en_route", "working", "with_point", "accepted", "estimate_rejected"}
CLOSED = {"completed", "cancelled", "declined"}


def reusable(rows):
    """The existing order to reuse per key. A key that stands for an unfinished state never reuses a closed order,
    so a later run creates a new one once the earlier fixture has been completed or cancelled."""
    found = {}
    for row in rows:
        for key, *_ in ORDERS:
            if MARK.format(key) in (row.get("note") or "") and not (key in OPEN_KEYS and row.get("status") in CLOSED):
                found[key] = row
    return found


def keep_pro_profile(call, business, pro, specialist_id):
    """What the Pro profile and support screens show (PR-HS-069, PR-HS-079)."""
    call("PUT", f"/partner/specialists/{specialist_id}/profile", business,
         {"specialtyRu": "Сантехник", "specialtyKk": "Сантехник", "specialtyEn": "Plumber", "experienceYears": 5}, statuses=(204,))
    if not call("GET", "/pro/support-requests", pro):
        call("PUT", f"/pro/support-requests/{uuid.uuid4()}", pro,
             {"category": "app", "message": "Тестовое обращение: не открывается расписание."}, statuses=(200, 201))


def keep_rejected_estimate(call, job, pro, client, title, amount):
    """An estimate the client declined (PR-HS-045)."""
    estimates = call("GET", f"/booking-requests/{job}/estimates", client)
    if any(e.get("status") == "rejected" for e in estimates):
        return
    proposed = next((e for e in estimates if e.get("status") == "proposed"), None)
    est = proposed or call("POST", f"/pro/jobs/{job}/estimates", pro, {"kind": "estimate", "title": title, "amountTenge": amount}, statuses=(200, 201))
    call("POST", f"/booking-requests/{job}/estimates/{est['id']}/reject", client)


def publish_review(call, job, client, operator):
    """A new review waits for moderation; the Pro "Reviews" screens show published ones only (PR-HS-061/063)."""
    review = call("GET", f"/booking-requests/{job}/review", client)
    if not review["published"]:
        call("PUT", f"/control/reviews/{review['id']}/publication", operator(), {"published": True, "reason": "DEV demo data"}, statuses=(204,))


def main():
    assert sm.kc.REALM == "zangar-dev" and sm.HS == "https://zangar-dev-home-services.onrender.com"
    sm.ds._install_header_and_tolerant_admin()
    assert sm.call("GET", "/actuator/health/readiness", timeout=120)[0] == 200
    code = df.configure_test_phones()
    sm.kc.sms_code = lambda phone: code

    def tok(client, name, phone):
        return sm.kc.tokens(client, {"username": name, "phone": phone})["access_token"]

    business = tok("zangar-business", "zangar-demo-business", df.BUSINESS_PHONE)
    pro = tok("zangar-pro", "zangar-demo-pro", df.PRO_PHONE)
    client = tok("zangar-client", "zangar-demo-client", df.CLIENT_PHONE)
    # B2: the fixture customer carries a profile name so partner/Pro views show the masked customerName.
    sm.call("PUT", "/api/v1/me/profile", client, {"displayName": "Демо Клиент", "surname": "Тестова"})

    def call(method, path, token, data=None, *, statuses=(200,), key=None):
        status, response = sm.call(method, "/api/v1" + path, token, data, key)
        assert status in statuses, f"{method} {path}: HTTP {status}"
        return response

    offers = {row["title"]: row for row in call("GET", "/partner/services", business)}
    spec = [row["id"] for row in call("GET", "/partner/specialists", business) if row["name"] == df.SPECIALIST_NAME]
    assert len(spec) == 1, "run home-services-dev-device-fixtures first"
    keep_pro_profile(call, business, pro, spec[0])
    mine = reusable(call("GET", "/booking-requests", client))

    def slot(service_id, days, n=1):
        """A free slot, never the first of the day (the device fixtures hold those for the same specialist); n varies the hour per order."""
        day = (dt.datetime.now(sm.ZONE) + dt.timedelta(days=days)).date()
        free = [r["start"] for r in call("GET", f"/services/{service_id}/slots?date={day}", client) if r["available"]]
        assert free, f"no free slot on {day}"
        return free[n % len(free)] if len(free) > 1 else free[0]

    def assign(job, offer_id, days, n):
        """Assign the specialist; when the specialist is busy at that time (409) move the order to another free slot once and retry."""
        status, response = sm.call("POST", f"/api/v1/partner/booking-requests/{job}/assign", business, {"specialistId": spec[0]})
        if status == 409:
            call("POST", f"/booking-requests/{job}/reschedule", client, {"slot": slot(offer_id, days + 3, n + 2)}, statuses=(200,))
            status, response = sm.call("POST", f"/api/v1/partner/booking-requests/{job}/assign", business, {"specialistId": spec[0]})
        assert status == 200, f"assign {job}: HTTP {status}"
        return response["status"]

    def upload(path_reserve, token, body, jpeg, confirm_path):
        reserved = call("POST", path_reserve, token, body, statuses=(200, 201))
        assert sm.put_object(reserved["uploadUrl"], jpeg, body["contentType"]) in (200, 201, 204), "PUT failed"
        call("POST", confirm_path(reserved["photo"]["id"]), token, statuses=(200,))
        return reserved["photo"]["id"]

    def work_photo(job, kind, asset):
        jpeg = (SEED / asset).read_bytes()
        upload(f"/pro/jobs/{job}/photos", pro, {"kind": kind, "contentType": "image/jpeg", "sizeBytes": len(jpeg)}, jpeg,
               lambda pid: f"/pro/jobs/{job}/photos/{pid}/confirm")

    def photo_count(job, kind):
        return len([p for p in call("GET", f"/booking-requests/{job}/photos", client) if p.get("kind") == kind])

    def operator():
        return tok("zangar-control", df.OPERATOR, df.CONTROL_PHONE)

    out = {}
    for n, (key, index, days) in enumerate(ORDERS):
        title, _desc, _price, _note = df.OFFERS[index]
        offer = offers[title + " · DEV"]
        payload = {
            "serviceId": offer["id"], "slot": slot(offer["id"], days + index, n + 1),
            "street": "Учебный проезд, 12 (тестовый адрес)", "apartment": str(30 + index), "note": MARK.format(key) + " тестовый заказ",
            "latitude": 43.2389, "longitude": 76.8897,
        }
        if key == "with_point":
            payload["urgent"] = True
        order = mine.get(key) or call("POST", "/booking-requests", client, payload,
        statuses=(201,), key="orders-demo-" + secrets.token_hex(8))
        job, status = order["id"], order["status"]
        out[key] = {"id": job, "number": order.get("orderNumber")}
        if key == "cancelled":
            if status not in ("cancelled", "completed"):
                call("POST", f"/booking-requests/{job}/cancel", client, {"reason": "Тестовая отмена: планы изменились"}, statuses=(200, 204))
            continue
        if status == "pending":
            status = call("POST", f"/partner/booking-requests/{job}/confirm", business)["status"]
        if key == "awaiting_master":
            continue
        if status in ("pending", "confirmed"):
            status = assign(job, offer["id"], days, n)
        order_of = ["assigned", "accepted", "en_route", "arrived", "in_progress", "completed"]
        done = key.startswith("completed") or key == "payment_ready"

        def advance(target):
            nonlocal status
            while status in df.NEXT_JOB_ACTION and order_of.index(status) < order_of.index(target):
                status = call("POST", f"/pro/jobs/{job}/{df.NEXT_JOB_ACTION[status]}", pro)["status"]

        advance({"master_assigned": "assigned", "accepted": "accepted", "en_route": "en_route"}.get(key, "in_progress"))
        if key == "estimate_rejected":
            keep_rejected_estimate(call, job, pro, client, title, df.OFFERS[index][2])
        if key in ("working", "completed_no_review", "completed_reviewed", "payment_ready") and status in ("arrived", "in_progress"):
            # The API takes the master's photos and estimates only after arrival and before completion.
            if photo_count(job, "before") == 0:
                work_photo(job, "before", "svc-faucet-repair.jpg")
            estimates = call("GET", f"/booking-requests/{job}/estimates", client)
            if not any(e.get("kind") == "estimate" and e.get("status") == "approved" for e in estimates):
                proposed = next((e for e in estimates if e.get("status") == "proposed"), None)
                est = proposed or call("POST", f"/pro/jobs/{job}/estimates", pro, {"kind": "estimate", "title": title, "amountTenge": df.OFFERS[index][2]}, statuses=(200, 201))
                call("POST", f"/booking-requests/{job}/estimates/{est['id']}/approve", client)
            if done and photo_count(job, "after") == 0 and status == "in_progress":
                work_photo(job, "after", "faucet.jpg")
        if done:
            advance("completed")
        if key == "payment_ready":
            # Payment is only possible after completion confirmation (owner decision); the call is idempotent.
            call("POST", f"/booking-requests/{job}/confirm-completion", client)
        if key == "completed_reviewed":
            try:
                call("GET", f"/booking-requests/{job}/review", client)
            except AssertionError:
                jpeg = (SEED / "svc-socket.jpg").read_bytes()
                pid = upload("/me/review-photos", client, {"contentType": "image/jpeg", "sizeBytes": len(jpeg)}, jpeg, lambda p: f"/me/review-photos/{p}/confirm")
                call("POST", f"/booking-requests/{job}/review", client, {"rating": 5, "comment": "Тестовый отзыв: всё сделано аккуратно.",
                     "punctual": True, "quality": True, "tidy": False, "photoIds": [pid]}, statuses=(200, 201))
            publish_review(call, job, client, operator)
    tabs = {t: call("GET", f"/me/orders?tab={t}&limit=50", client) for t in ("active", "completed", "cancelled")}
    assert tabs["active"]["counts"]["active"] >= 4 and tabs["completed"]["counts"]["completed"] >= 2 and tabs["cancelled"]["counts"]["cancelled"] >= 1, "orders tabs mismatch"
    detail = call("GET", f"/me/orders/{out['completed_reviewed']['id']}", client)
    assert detail["review"] and detail["review"]["photos"], "review with a photo is expected"
    payable = call("GET", f"/me/orders/{out['payment_ready']['id']}", client)
    assert payable["card"]["status"] == "completed", "the payment fixture order must be completed"
    assert payable["completionConfirmedAt"], "the payment fixture order must have its completion confirmed"
    assert (payable["card"]["finalPrice"] or 0) > 0, (
        "the payment fixture order has no approved estimate: the Client only pays the approved estimate total, so this order cannot be paid. "
        "Recreate it with a fresh marker if it predates the estimate step."
    )
    print("DEV orders fixtures verified:", json.dumps({k: v["number"] for k, v in out.items()}, ensure_ascii=False))


if __name__ == "__main__":
    main()
