"""Seed one synthetic cross-app dataset through the DEV Identity and Home Services APIs."""
import datetime as dt
import json
import os
import re
import secrets
import subprocess
import time
import urllib.parse
import urllib.request
import uuid

import dev_smoke as sm

CLIENT_PHONE = "+77019990001"
BUSINESS_PHONE = "+77019990002"
PRO_PHONE = "+77019990003"
CONTROL_PHONE = "+77019990004"
OPERATOR = "zangar-demo-control"


def render_var(name):
    return subprocess.check_output(
        ["python", "platform/identity/scripts/render_env.py", "get", name], text=True
    ).strip()


def configure_test_phones():
    assert render_var("ZANGAR_ENV") == "dev", "expected the Identity DEV environment"
    code = render_var("ZANGAR_OTP_TEST_CODE")
    existing = render_var("ZANGAR_OTP_TEST_NUMBERS")
    numbers = set(existing.split(","))
    assert re.fullmatch(r"\d{6}", code) and CLIENT_PHONE in numbers, "existing Client test login is required"
    assert all(re.fullmatch(r"\+7701999\d{4}", value) for value in numbers)
    desired = numbers | {BUSINESS_PHONE, PRO_PHONE, CONTROL_PHONE}
    assert len(desired) <= 10
    if desired != numbers:
        subprocess.run(
            ["python", "platform/identity/scripts/render_env.py", "put", "ZANGAR_OTP_TEST_NUMBERS"],
            input=",".join(sorted(desired)), text=True, check=True,
        )
        print("Added synthetic numbers to the existing DEV allowlist")
        deploy_identity()
    return code


def render(method, path, body=None):
    headers = {"Authorization": "Bearer " + os.environ["RENDER_API_KEY"]}
    if body is not None:
        headers["Content-Type"] = "application/json"
    request = urllib.request.Request(
        "https://api.render.com/v1" + path, method=method, headers=headers,
        data=None if body is None else json.dumps(body).encode(),
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        body = response.read()
        return json.loads(body) if body else None


def deploy_identity():
    """A new deploy (not a restart): Render applies changed environment variables only to a new deploy."""
    service = "/services/" + os.environ["SID"]
    deploy = (render("POST", service + "/deploys", {}) or {}).get("id")
    assert deploy, "Render returned no deploy id"
    for _ in range(120):
        state = render("GET", service + "/deploys/" + deploy)["status"]
        if state == "live":
            return
        assert state not in {"build_failed", "update_failed", "canceled", "deactivated", "pre_deploy_failed"}, state
        time.sleep(5)
    raise RuntimeError("Identity deploy did not finish")


def account_by_name(name):
    status, rows = sm.kc.adm("GET", "/users?" + urllib.parse.urlencode({"username": name, "exact": "true"}))
    assert status == 200 and len(rows) <= 1, f"lookup {name}: HTTP {status}"
    return rows[0] if rows else None


def set_role(user_id, role):
    status, payload = sm.kc.adm("GET", f"/roles/{role}")
    assert status == 200, f"role lookup: HTTP {status}"
    status, _ = sm.kc.adm("POST", f"/users/{user_id}/role-mappings/realm", [payload])
    assert status == 204, f"role assignment: HTTP {status}"


def phone_account(name, phone, role, first, last):
    account = account_by_name(name)
    matches = sm.kc.users_by_phone(phone)
    if account:
        assert len(matches) == 1 and matches[0]["id"] == account["id"], f"fixture identity mismatch: {name}"
    else:
        assert not matches, f"reserved test phone already in use: {phone}"
        status, _ = sm.kc.adm("POST", "/users", {
            "username": name, "firstName": first, "lastName": last, "enabled": True,
            "attributes": {"phone_number": [phone], "phone_number_verified": ["true"]},
        })
        assert status == 201, f"create {name}: HTTP {status}"
        account = account_by_name(name)
    set_role(account["id"], role)
    return account["id"]


def api(method, path, token, data=None, *, statuses=(200,), key=None):
    status, response = sm.call(method, "/api/v1" + path, token, data, key)
    assert status in statuses, f"{method} {path}: HTTP {status}"
    return response


SPECIALIST_NAME = "Ерлан Омаров"
FINISHED = ("completed", "cancelled", "declined")
NEXT_JOB_ACTION = {"assigned": "accept", "accepted": "depart", "en_route": "arrive", "arrived": "start", "in_progress": "complete"}
OFFERS = [
    ("Замена кухонного смесителя", "Демонтаж старого смесителя, установка нового и проверка соединений.", 8500, "Домофон не работает, позвоните по телефону."),
    ("Замена розетки", "Проверка подключения и замена одной розетки. Розетка предоставляется клиентом.", 6500, "Охрана пропустит по имени."),
    ("Прочистка сифона", "Разборка сифона, удаление засора и проверка слива.", 7500, "Вода медленно уходит в кухне."),
]


def agree_price(call, job, pro, client, title, amount):
    """An order without a fixed price is completed only after the customer approved an estimate."""
    estimates = call("GET", f"/booking-requests/{job}/estimates", client)[1]
    if any(e.get("kind") == "estimate" and e.get("status") == "approved" for e in estimates):
        return
    proposed = next((e for e in estimates if e.get("status") == "proposed"), None)
    est = proposed or call("POST", f"/pro/jobs/{job}/estimates", pro, {"kind": "estimate", "title": title, "amountTenge": amount}, statuses=(200, 201))[1]
    call("POST", f"/booking-requests/{job}/estimates/{est['id']}/approve", client)


def ensure_specialist(call, control, business, business_id, pro_id):
    """Creates the partner and specialist once. When they are already linked the existing specialist is found again."""
    status, partner = call("POST", "/control/partners", control, {"name": "Мастерская «Дом в порядке» · DEV", "memberSubject": business_id}, statuses=(201, 409))
    if status == 201:
        return call("POST", f"/control/partners/{partner['id']}/specialists", control, {"name": SPECIALIST_NAME, "memberSubject": pro_id}, statuses=(201,))[1]["id"]
    found = [row["id"] for row in call("GET", "/partner/specialists", business)[1] if row["name"] == SPECIALIST_NAME]
    assert len(found) == 1, "partner is linked but its fixture specialist is missing: fix it in Control, then run again"
    return found[0]


def ensure_dataset(call, tokens, specialist, new_slot):
    """Brings the three demo orders to their target state. Everything that already exists is reused and only the missing steps run."""
    business, pro, client = tokens["business"], tokens["pro"], tokens["client"]
    offers = {row["title"]: row for row in call("GET", "/partner/services", business)[1]}
    orders = {}
    for row in call("GET", "/booking-requests", client)[1]:
        # An order that is still open wins over a finished one of the same service.
        if row["serviceId"] not in orders or orders[row["serviceId"]]["status"] in FINISHED:
            orders[row["serviceId"]] = row
    jobs = []
    for index, (title, description, price, note) in enumerate(OFFERS):
        offer = offers.get(title + " · DEV")
        if offer is None:
            offer = call("POST", "/partner/services", business, {
                "city": "almaty", "title": title + " · DEV", "summary": description, "categoryId": "3f1c0001-0000-4000-8000-000000000004",
                "priceFrom": price, "masterName": SPECIALIST_NAME,
                "included": ["Выезд мастера", "Проверка после работы"],
                "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60,
            }, statuses=(201,))[1]
        elif "categoryId" in offer and offer["categoryId"] is None and not offer.get("archived"):
            # Created before a category was required: without one the category catalogue hides it.
            call("PUT", f"/partner/services/{offer['id']}", business, {
                "title": offer["title"], "summary": offer["summary"], "priceFrom": offer["priceFrom"], "masterName": offer["master"]["name"],
                "included": offer.get("included") or [], "workStart": offer["hours"]["start"], "workEnd": offer["hours"]["end"],
                "slotMinutes": offer["slotMinutes"], "categoryId": "3f1c0001-0000-4000-8000-000000000004",
                "serviceType": offer.get("serviceType"), "visitFee": offer.get("visitFee"),
            })
        order = orders.get(offer["id"])
        # The assigned order is the one the Pro lifecycle E2E drives to completion: once finished, a new one is needed.
        if order is None or (index == 1 and order["status"] in FINISHED):
            order = call("POST", "/booking-requests", client, {
                "serviceId": offer["id"], "slot": new_slot(offer["id"], index),
                "street": "Учебный проезд, 12 (тестовый адрес)", "apartment": str(20 + index), "note": note,
                "latitude": 43.2389, "longitude": 76.8897,
            }, statuses=(201,), key=f"device-fixture-{secrets.token_hex(8)}")[1]
        jobs.append(order["id"])
        status = order["status"]
        if index > 0:
            if status == "pending":
                status = call("POST", f"/partner/booking-requests/{order['id']}/confirm", business)[1]["status"]
            if status in ("pending", "confirmed"):
                status = call("POST", f"/partner/booking-requests/{order['id']}/assign", business, {"specialistId": specialist})[1]["status"]
        if index == 2:
            while status in NEXT_JOB_ACTION:
                if status == "in_progress":
                    agree_price(call, order["id"], pro, client, "Прочистка сифона", 7500)
                status = call("POST", f"/pro/jobs/{order['id']}/{NEXT_JOB_ACTION[status]}", pro)[1]["status"]
            if not call("GET", f"/booking-requests/{order['id']}/disputes", client)[1]:
                call("POST", f"/booking-requests/{order['id']}/disputes", client, {
                    "reason": "quality", "description": "Тестовый спор: после прочистки под мойкой появилась капля.",
                }, statuses=(200, 201))
    return jobs


def seed():
    assert sm.kc.REALM == "zangar-dev"
    assert sm.kc.KC == "https://zangar-identity-dev.onrender.com"
    assert sm.HS == "https://zangar-dev-home-services.onrender.com"
    sm.ds._install_header_and_tolerant_admin()
    status, _ = sm.call("GET", "/actuator/health/readiness", timeout=120)
    assert status == 200, f"Home Services DEV readiness: HTTP {status}"
    code = configure_test_phones()

    # The validated DEV-only allowlist makes the existing fixed code available for these distinct phone accounts.
    sm.kc.sms_code = lambda phone: code
    business_id = phone_account("zangar-demo-business", BUSINESS_PHONE, "business", "Мадина", "Сейтова")
    pro_id = phone_account("zangar-demo-pro", PRO_PHONE, "pro", "Ерлан", "Омаров")
    def access(client, user, otp=None):
        return sm.kc.tokens(client, user, otp=otp)["access_token"]

    business = access("zangar-business", {"username": "zangar-demo-business", "phone": BUSINESS_PHONE})
    pro = access("zangar-pro", {"username": "zangar-demo-pro", "phone": PRO_PHONE})
    client = access("zangar-client", {"username": "zangar-demo-client", "phone": CLIENT_PHONE})
    assert sm.kc.verify(business)["sub"] == business_id
    assert sm.kc.verify(pro)["sub"] == pro_id
    assert sm.kc.verify(client)["sub"] not in {business_id, pro_id}
    # DEV-only owner-approved exception (ADR-007 amendment): the operator signs in to Control with a phone number and the fixed test code.
    operator_id = phone_account(OPERATOR, CONTROL_PHONE, "control", "Дана", "Алимова")
    control = access("zangar-control", {"username": OPERATOR, "phone": CONTROL_PHONE})
    claims = sm.kc.verify(control, audience="zangar-control-api")
    assert claims["sub"] == operator_id and "control" in claims["roles"]

    def call(method, path, token, data=None, *, statuses=(200,), key=None):
        status, response = sm.call(method, "/api/v1" + path, token, data, key)
        assert status in statuses, f"{method} {path}: HTTP {status}"
        return status, response

    def new_slot(service_id, index):
        day = (dt.datetime.now(sm.ZONE) + dt.timedelta(days=index + 2)).date()
        slots = call("GET", f"/services/{service_id}/slots?date={day}", client)[1]
        return next(row["start"] for row in slots if row["available"])

    specialist = ensure_specialist(call, control, business, business_id, pro_id)
    jobs = ensure_dataset(call, {"business": business, "pro": pro, "client": client}, specialist, new_slot)

    demo_titles = [row["title"] for row in api("GET", "/partner/services", business) if row["title"].endswith(" · DEV")]
    assert sorted(demo_titles) == sorted(title + " · DEV" for title, *_ in OFFERS), f"fixtures must not duplicate offers: {demo_titles}"
    assert len(set(jobs)) == len(OFFERS) == len(jobs), "one order per demo offer"
    assert set(jobs) <= {order["id"] for order in api("GET", "/partner/booking-requests", business)}
    assert set(jobs[1:]) <= {job["id"] for job in api("GET", "/pro/jobs", pro)}
    assert jobs[2] in {dispute["bookingId"] for dispute in api("GET", "/control/disputes", control)}
    support_id = uuid.uuid5(uuid.NAMESPACE_URL, "zangar-dev-fixture-support/" + jobs[0])  # stable: a second run updates, never duplicates
    api("PUT", f"/me/support-requests/{support_id}", client, {
        "category": "order", "message": "Тестовый вопрос: где посмотреть, кто назначен на заявку?",
        "bookingId": jobs[0],
    }, statuses=(200, 201))
    assert str(support_id) in {row["id"] for row in api("GET", "/control/support-requests", control)}
    print("DEV fixtures verified: three offers, pending/assigned/completed orders, open dispute and support question")


if __name__ == "__main__":
    seed()
