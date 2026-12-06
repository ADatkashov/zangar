"""Seed one synthetic cross-app dataset through the DEV Identity and Home Services APIs."""
import base64
import datetime as dt
import json
import os
from pathlib import Path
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
    desired = numbers | {BUSINESS_PHONE, PRO_PHONE}
    assert len(desired) <= 10
    if desired != numbers:
        subprocess.run(
            ["python", "platform/identity/scripts/render_env.py", "put", "ZANGAR_OTP_TEST_NUMBERS"],
            input=",".join(sorted(desired)), text=True, check=True,
        )
        print("Added two synthetic numbers to the existing DEV allowlist")
        restart_identity()
    return code


def render(method, path):
    request = urllib.request.Request(
        "https://api.render.com/v1" + path, method=method,
        headers={"Authorization": "Bearer " + os.environ["RENDER_API_KEY"]},
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        body = response.read()
        return json.loads(body) if body else None


def restart_identity():
    service = "/services/" + os.environ["SID"]
    def latest():
        rows = render("GET", service + "/deploys?limit=1")
        return rows[0]["deploy"] if rows else {}

    previous = latest().get("id")
    operation = render("POST", service + "/restart") or {}
    deploy = operation.get("id") or operation.get("deploy", {}).get("id")
    for _ in range(90):
        current = render("GET", service + "/deploys/" + deploy) if deploy else latest()
        if not current or current.get("id") == previous:
            time.sleep(5)
            continue
        state = current["status"]
        if state == "live":
            return
        assert state not in {"build_failed", "update_failed", "canceled", "deactivated", "pre_deploy_failed"}, state
        time.sleep(5)
    raise RuntimeError("Identity restart did not finish")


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


def operator_credentials():
    existing = account_by_name(OPERATOR)
    assert existing is None, "operator fixture already exists; use the original encrypted delivery"
    password, otp = secrets.token_urlsafe(24), secrets.token_hex(10)
    credentials = [
        {"type": "password", "value": password, "temporary": False},
        {"type": "otp", "secretData": json.dumps({"value": otp}),
         "credentialData": json.dumps({"subType": "totp", "digits": 6, "period": 30, "algorithm": "HmacSHA1"})},
    ]
    status, _ = sm.kc.adm("POST", "/users", {
        "username": OPERATOR, "firstName": "Дана", "lastName": "Алимова",
        "enabled": True, "credentials": credentials,
    })
    assert status == 201, f"create operator: HTTP {status}"
    user = account_by_name(OPERATOR)
    bundle = json.dumps({
        "username": OPERATOR, "password": password,
        "authenticator_setup_key": base64.b32encode(otp.encode()).decode().rstrip("="),
    }).encode()
    temp = Path(os.environ["RUNNER_TEMP"])
    subprocess.run([
        "openssl", "cms", "-encrypt", "-aes-256-gcm", "-binary", "-outform", "DER",
        "-out", str(temp / "zangar-dev-operator.cms"), str(temp / "zangar-recipient.pem"),
    ], input=bundle, check=True)
    set_role(user["id"], "control")
    return {"username": OPERATOR, "password": password}, otp


def api(method, path, token, data=None, *, statuses=(200,), key=None):
    status, response = sm.call(method, "/api/v1" + path, token, data, key)
    assert status in statuses, f"{method} {path}: HTTP {status}"
    return response


def seed():
    assert sm.kc.REALM == "zangar-dev"
    assert sm.kc.KC == "https://zangar-identity-dev.onrender.com"
    assert sm.HS == "https://zangar-dev-home-services.onrender.com"
    sm.ds._install_header_and_tolerant_admin()
    status, _ = sm.call("GET", "/actuator/health/readiness", timeout=120)
    assert status == 200, f"Home Services DEV readiness: HTTP {status}"
    assert account_by_name(OPERATOR) is None, "fixture already started; be explicit before changing accounts"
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
    operator, secret = operator_credentials()
    control = access("zangar-control", operator, sm.kc.totp(secret))
    assert "control" in sm.kc.verify(control, audience="zangar-control-api")["roles"]

    partner = api("POST", "/control/partners", control, {
        "name": "Мастерская «Дом в порядке» · DEV", "memberSubject": business_id,
    }, statuses=(201,))
    specialist = api("POST", f"/control/partners/{partner['id']}/specialists", control, {
        "name": "Ерлан Омаров", "memberSubject": pro_id,
    }, statuses=(200, 201))["id"]
    jobs = []
    for index, (title, description, price, note) in enumerate([
        ("Замена кухонного смесителя", "Демонтаж старого смесителя, установка нового и проверка соединений.", 8500, "Новый смеситель уже куплен."),
        ("Замена розетки", "Проверка подключения и замена одной розетки. Розетка предоставляется клиентом.", 6500, "Одна розетка у рабочего стола."),
        ("Прочистка сифона", "Разборка сифона, удаление засора и проверка слива.", 7500, "Вода медленно уходит в кухонной мойке."),
    ]):
        offer = api("POST", "/partner/services", business, {
            "city": "almaty", "title": title + " · DEV", "summary": description,
            "priceFrom": price, "masterName": "Ерлан Омаров",
            "included": ["Выезд мастера", "Проверка после работы"],
            "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60,
        }, statuses=(201,))
        day = (dt.datetime.now(sm.ZONE) + dt.timedelta(days=index + 2)).date()
        slots = api("GET", f"/services/{offer['id']}/slots?date={day}", client)
        slot = next(row["start"] for row in slots if row["available"])
        order = api("POST", "/booking-requests", client, {
            "serviceId": offer["id"], "slot": slot,
            "street": "Учебный проезд, 12 (тестовый адрес)", "apartment": str(20 + index), "note": note,
        }, statuses=(201,), key=f"device-fixture-{secrets.token_hex(8)}")
        jobs.append(order["id"])
        if index > 0:
            api("POST", f"/partner/booking-requests/{order['id']}/confirm", business)
            api("POST", f"/partner/booking-requests/{order['id']}/assign", business, {"specialistId": specialist})
        if index == 2:
            for action in ("accept", "depart", "arrive", "start", "complete"):
                api("POST", f"/pro/jobs/{order['id']}/{action}", pro)
            api("POST", f"/booking-requests/{order['id']}/disputes", client, {
                "reason": "quality", "description": "Тестовый спор: после прочистки под мойкой появилась капля.",
            }, statuses=(200, 201))

    assert set(jobs) <= {order["id"] for order in api("GET", "/partner/booking-requests", business)}
    assert set(jobs[1:]) <= {job["id"] for job in api("GET", "/pro/jobs", pro)}
    assert jobs[2] in {dispute["bookingId"] for dispute in api("GET", "/control/disputes", control)}
    support_id = uuid.uuid4()
    api("PUT", f"/me/support-requests/{support_id}", client, {
        "category": "order", "message": "Тестовый вопрос: где посмотреть, кто назначен на заявку?",
        "bookingId": jobs[0],
    }, statuses=(200, 201))
    assert str(support_id) in {row["id"] for row in api("GET", "/control/support-requests", control)}
    print("DEV fixtures verified: three offers, pending/assigned/completed orders, open dispute and support question")


if __name__ == "__main__":
    seed()
