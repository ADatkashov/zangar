"""DEV-only states for the Pro and Business screen captures. Public APIs only (no SQL, no DELETE); safe to repeat.

STATE=accounts  master invited but not confirmed (+77019990009), deactivated by the company (+77019990010),
                restricted (+77019990005), a master without an app account, company weekdays and city.
                New numbers redeploy DEV Identity.
STATE=clean     closes the fixture master's other unfinished jobs, so an accepted job of today can show on «Today».
STATE=new       one new, not yet accepted assignment of today for the fixture master.
STATE=solo      one accepted assignment of today for a master of Home Services only (+77019990009, after
                STATE=accounts and his invitation was accepted in Pro).
STATE=control   an open dispute with a photo from the customer, and a fixture service with attributes (Control frames
                CT-HS-069 and CT-HS-060).
Prints no secrets."""
import datetime as dt
import json
import os
import secrets
import subprocess
import uuid
from pathlib import Path

import dev_device_fixtures as df
import dev_smoke as sm
import dev_specialist_link as link

INVITED = ("zangar-demo-pro-invited", "+77019990009")
DEACTIVATED = ("zangar-demo-pro-off", "+77019990010")
PARTNER_NAME = "Мастерская «Дом в порядке» · DEV"
NAMES = {"invited": "Приглашённый Мастер DEV", "deactivated": "Отключённый Мастер DEV", "no_app": "Мастер без приложения DEV"}
NEW_MARK = "[pro-demo:new:{}]"
SOLO_MARK = "[pro-demo:solo:{}]"
DISPUTE_PHOTO = Path(__file__).resolve().parent / "seed" / "category-plumbing.jpg"
APPLICATION_NAME = "DEV Заявка на проверке"
ZONES = (("Центр · DEV", True, 43.23, 76.90), ("Запад · DEV", False, 43.23, 76.83))
SUPPORT = (("order", "Тестовое обращение: мастер задерживается, подскажите время."),
           ("app", "Тестовое обращение: не открывается фото в чате."))
ATTRIBUTES = [{"code": "warranty_days", "value": "30"}, {"code": "materials_included", "value": "нет"}]
NEW_CLIENT_PHONE = "+77019990008"
OPEN = ("assigned", "accepted", "en_route", "arrived", "in_progress")


def to_close(jobs, keep_mark, notes):
    """The unfinished jobs that keep the accepted job of today off «Today»: under way, or a new assignment."""
    return [j for j in jobs if j["status"] in OPEN and j["status"] != "accepted" and keep_mark not in notes.get(j["id"], "")]


def ensure_numbers():
    numbers = set(df.render_var("ZANGAR_OTP_TEST_NUMBERS").split(","))
    wanted = numbers | {INVITED[1], DEACTIVATED[1]}
    if wanted != numbers:
        assert len(wanted) <= 10, "DEV OTP test allowlist is full"
        subprocess.run(["python", "platform/identity/scripts/render_env.py", "put", "ZANGAR_OTP_TEST_NUMBERS"],
                       input=",".join(sorted(wanted)), text=True, check=True)
        print("Added the capture numbers to the DEV allowlist")
        df.deploy_identity()


def main():
    state = os.environ["STATE"]
    assert state in ("accounts", "clean", "new", "solo", "control", "pair"), state
    assert sm.kc.REALM == "zangar-dev" and sm.HS == "https://zangar-dev-home-services.onrender.com"
    sm.ds._install_header_and_tolerant_admin()
    assert sm.call("GET", "/actuator/health/readiness", timeout=120)[0] == 200, "Home Services DEV not ready"
    code = df.configure_test_phones()
    if state == "accounts":
        ensure_numbers()
    sm.kc.sms_code = lambda phone: code

    def tok(client, name, phone):
        return sm.kc.tokens(client, {"username": name, "phone": phone})["access_token"]

    def call(method, path, token, data=None, *, statuses=(200,), key=None):
        status, response = sm.call(method, "/api/v1" + path, token, data, key)
        assert status in statuses, f"{method} {path}: HTTP {status}"
        return response

    if state == "control":  # signs the Business in only to create a missing manual return
        control_data(call, tok("zangar-client", "zangar-demo-client", df.CLIENT_PHONE),
                     tok("zangar-control", df.OPERATOR, df.CONTROL_PHONE),
                     lambda: tok("zangar-business", "zangar-demo-business", df.BUSINESS_PHONE))
        return
    business = tok("zangar-business", "zangar-demo-business", df.BUSINESS_PHONE)
    team = {r["name"]: r for r in call("GET", "/partner/specialists", business)}
    assert df.SPECIALIST_NAME in team, "run home-services-dev-device-fixtures first"

    if state == "accounts":
        accounts(call, tok, business, team)
        return

    # The fixture master also works in Beauty, so Pro shows him the direction chip; this one does not.
    master = NAMES["invited"] if state == "solo" else df.SPECIALIST_NAME
    account = (INVITED[0], INVITED[1]) if state == "solo" else ("zangar-demo-pro", df.PRO_PHONE)
    if state == "solo":
        assert team.get(master, {}).get("linked"), "accept the invitation in Pro first (STATE=accounts)"
    pro = tok("zangar-pro", *account)
    client = tok("zangar-client", "zangar-demo-client", df.CLIENT_PHONE)
    notes = {r["id"]: r.get("note") or "" for r in call("GET", "/booking-requests", client)}
    today = dt.datetime.now(sm.ZONE).date()
    if state == "clean":
        closed = []
        for job in to_close(call("GET", "/pro/jobs", pro), NEW_MARK.format(today), notes):
            if job["id"] not in notes:
                print("left as it is, not a fixture client's order:", job.get("orderNumber"), job["status"])
                continue
            status = job["status"]
            if status == "assigned":
                call("POST", f"/pro/jobs/{job['id']}/accept", pro)
                status = "accepted"
            while status in df.NEXT_JOB_ACTION:
                if status == "in_progress":
                    agree(call, job["id"], pro, client)
                status = call("POST", f"/pro/jobs/{job['id']}/{df.NEXT_JOB_ACTION[status]}", pro)["status"]
            closed.append(job.get("orderNumber"))
        left = [(j.get("orderNumber"), j["status"], j["slot"][:10]) for j in call("GET", "/pro/jobs", pro) if j["status"] in OPEN]
        print("DEV_STATE " + json.dumps({"closed": closed, "open": left}, ensure_ascii=False))
        return

    if state == "solo":
        if any(j["status"] == "accepted" and j["slot"][:10] == today.isoformat() for j in call("GET", "/pro/jobs", pro)):
            print("DEV_STATE " + json.dumps({"solo": "already there"}))
            return
        call("PUT", "/pro/availability", pro, {"available": True})

    need_accept = False
    if state == "pair":  # one accepted and one not yet accepted job of today, for the same master
        mine = [j for j in call("GET", "/pro/jobs", pro) if j["slot"][:10] == today.isoformat() and j["id"] in notes]
        pending = [j for j in mine if j["status"] == "assigned"]
        need_accept = not any(j["status"] == "accepted" for j in mine)
        if need_accept and pending:
            call("POST", f"/pro/jobs/{pending.pop()['id']}/accept", pro)
            need_accept = False
        if pending and not need_accept:
            print("DEV_STATE " + json.dumps({"pair": "ready", "waiting": pending[0].get("orderNumber")}))
            return

    title = df.OFFERS[0][0]
    offer = {r["title"]: r for r in call("GET", "/partner/services", business)}[title + " · DEV"]["id"]
    free = [r["start"] for r in call("GET", f"/services/{offer}/slots?date={today}", client) if r["available"]]
    for slot in free:
        order = call("POST", "/booking-requests", client, {
            "serviceId": offer, "slot": slot, "street": "Учебный проезд, 12 (тестовый адрес)", "apartment": "70",
            "note": (SOLO_MARK if state == "solo" else NEW_MARK).format(today) + " тестовый заказ", "latitude": 43.2389, "longitude": 76.8897,
        }, statuses=(201,), key="pro-new-" + secrets.token_hex(8))
        call("POST", f"/partner/booking-requests/{order['id']}/confirm", business)
        status, _ = sm.call("POST", f"/api/v1/partner/booking-requests/{order['id']}/assign", business, {"specialistId": team[master]["id"]})
        if status == 200:
            if state == "solo" or need_accept:
                call("POST", f"/pro/jobs/{order['id']}/accept", pro)
            print("DEV_STATE " + json.dumps({state: order.get("orderNumber")}))
            if need_accept:  # that one is the accepted job; the next is left waiting
                need_accept = False
                continue
            return
        assert status == 409, f"assign: HTTP {status}"
        call("POST", f"/booking-requests/{order['id']}/cancel", client, {"reason": "Тестовые данные: мастер занят"}, statuses=(200, 204))
    raise AssertionError("no free slot left today")


def control_data(call, client, control, business):
    mine = {r["id"]: r for r in call("GET", "/booking-requests", client)}
    open_ones = [d for d in call("GET", "/control/disputes", control) if d["status"] == "open" and d["bookingId"] in mine]
    assert open_ones, "no open dispute of the fixture client: run home-services-dev-device-fixtures first"
    dispute = open_ones[0]
    thread = f"/booking-requests/{dispute['bookingId']}/disputes/{dispute['id']}"
    if not any(p["status"] == "uploaded" for m in call("GET", thread + "/messages", client) for p in m["photos"]):
        jpeg = DISPUTE_PHOTO.read_bytes()
        upload = call("POST", thread + "/photos", client, {"contentType": "image/jpeg", "sizeBytes": len(jpeg)}, statuses=(201,))
        assert sm.put_object(upload["uploadUrl"], jpeg, "image/jpeg") in (200, 201, 204), "photo upload failed"
        call("POST", f"{thread}/photos/{upload['photo']['id']}/confirm", client)
        call("POST", thread + "/messages", client, {"id": str(uuid.uuid4()), "body": "Тестовое фото: капля под мойкой.",
                                                    "photoIds": [upload["photo"]["id"]]}, statuses=(200, 201))
    title = df.OFFERS[0][0] + " · DEV"
    service = [s for s in call("GET", "/control/services", control) if s["title"] == title]
    assert service, "fixture service not found"
    if not call("GET", f"/control/services/{service[0]['id']}/attributes", control):  # a replace would hide other codes
        call("PUT", f"/control/services/{service[0]['id']}/attributes", control, {"items": ATTRIBUTES})
    zones(call, control)
    support(call, client, control, list(mine.values()), sm.kc.verify(control)["sub"])
    application(call, control)
    review_master(call, control)
    returned = manual_return(call, client, control, list(mine.values()), business)
    print("DEV_STATE " + json.dumps({"disputeOrder": mine[dispute["bookingId"]].get("orderNumber"), "dispute": dispute["id"],
                                     "service": title, "return": returned}, ensure_ascii=False))


def zones(call, control):
    """Service areas for the zones screens; one stays switched off. They do not limit orders."""
    have = {z["name"] for z in call("GET", "/control/geo/zones?city=almaty&limit=100", control)["items"]}
    for name, active, lat, lon in ZONES:
        if name not in have:
            corners = ((lat, lon), (lat, lon + 0.05), (lat + 0.03, lon + 0.05), (lat + 0.03, lon))
            call("POST", "/control/geo/zones", control, {"city": "almaty", "name": name, "active": active,
                                                       "polygon": [{"lat": a, "lon": o} for a, o in corners]}, statuses=(201,))


def support(call, client, control, orders, operator):
    """An open request about an order assigned to the DEV operator, and one without an order."""
    rows = call("GET", "/me/support-requests", client)
    waiting = [r for r in rows if r["status"] == "open"]
    wanted = []
    for category, message in SUPPORT:
        about_order = category == "order"
        found = next((r for r in waiting if bool(r.get("bookingId")) == about_order), None)
        if not found:
            if len(waiting) >= 5:  # the customer's limit: answer a spare one to make room
                spare = next(r for r in reversed(waiting) if r not in wanted)
                call("POST", f"/control/support-requests/{spare['id']}/reply", control, {"reply": "Тестовый ответ DEV."})
                waiting.remove(spare)
            body = {"category": category, "message": message}
            if about_order:
                body["bookingId"] = next(r["id"] for r in orders if r["status"] != "cancelled")
            found = call("PUT", f"/me/support-requests/{uuid.uuid4()}", client, body, statuses=(200, 201))
            waiting.append(found)
        wanted.append(found)
    call("PUT", f"/control/support-requests/{wanted[0]['id']}/assignment", control, {"assigneeSubject": operator})


def application(call, control):
    """One company application waiting for Control, sent by the client that never ordered."""
    rows = call("GET", "/control/business-applications?size=100", control)
    if any((r.get("profile") or {}).get("tradeName") == APPLICATION_NAME and r["status"] in ("SUBMITTED", "UNDER_REVIEW")
           for r in rows):
        return
    import dev_business_onboarding as onboarding  # pulls in the native sign-in helpers only when needed

    token = onboarding.native_sign_in(NEW_CLIENT_PHONE)["access_token"]
    base = "/business-onboarding"
    version = call("GET", base + "/setup", token)["policy"]["version"]
    call("PUT", base + "/representative", token, {"firstName": "DEV", "lastName": "Applicant", "policyVersion": version})
    call("PUT", base + "/company", token, {"legalForm": "LLP", "registrationNumber": onboarding.fixture_identifier(),
                                           "officialName": APPLICATION_NAME, "sector": "home-services"})
    call("PUT", base + "/profile", token, {"tradeName": APPLICATION_NAME, "description": "Тестовая заявка компании DEV",
                                           "city": "almaty", "address": "Учебный проезд, 3 (тестовый адрес)",
                                           "phone": NEW_CLIENT_PHONE})
    onboarding.upload_logo(token)
    call("POST", base + "/submit", token, key=str(uuid.uuid4()))


def review_master(call, control):
    """One specialist request under review, for the Control queue and card."""
    page = call("GET", "/control/specialist-requests?limit=100", control)
    if page["counts"]["inReview"]:
        return
    new = sorted((r for r in page["items"] if r["status"] == "new"), key=lambda r: (not r.get("phone"), not r.get("specialtyRu")))
    if new:
        call("POST", f"/control/specialist-requests/{new[0]['id']}/decision", control, {"decision": "in_review"})


def manual_return(call, client, control, orders, business):
    """A direct payment the business confirmed and partly returned, and a support request about it. No money moves."""
    returns = call("GET", "/control/finance/payment-returns?limit=1", control)["items"]
    if returns:
        return "already there"
    payable = [(r, o) for r in orders if r["status"] == "completed"
               for o in [call("GET", f"/me/orders/{r['id']}/payment-options", client)] if o["payable"]]
    if len(payable) < 2:  # the last payable order belongs to the Client's payment screens
        return "skipped: fewer than two payable orders"
    order, options = payable[-1]
    receipt = {"amountTenge": options["amountTenge"], "method": options["methods"][0]["kind"]}
    intent = call("POST", f"/me/orders/{order['id']}/payment-intents", client, {"method": receipt["method"]}, statuses=(200, 201))
    call("POST", f"/me/payments/{intent['id']}/claim", client)
    token = business()
    call("POST", f"/partner/orders/{order['id']}/payment/confirm", token, receipt)
    call("POST", f"/partner/payments/{intent['id']}/returns", token,
         {**receipt, "amountTenge": min(1000, receipt["amountTenge"]), "reason": "Тестовый возврат DEV"}, key=str(uuid.uuid4()))
    waiting = [r for r in call("GET", "/me/support-requests", client) if r["status"] == "open"]
    if len(waiting) >= 5:  # the list is newest first: the oldest one makes room
        call("POST", f"/control/support-requests/{waiting[-1]['id']}/reply", control, {"reply": "Тестовый ответ DEV."})
    call("PUT", f"/me/support-requests/{uuid.uuid4()}", client, {
        "category": "payment", "bookingId": order["id"], "message": "Тестовое обращение: вопрос по возврату оплаты."}, statuses=(200, 201))
    return order.get("orderNumber")


def agree(call, job, pro, client):
    """An order without a fixed price is completed only after the client approved an estimate."""
    estimates = call("GET", f"/booking-requests/{job}/estimates", client)
    proposed = next((e for e in estimates if e.get("status") == "proposed"), None)
    if not proposed and any(e.get("kind") == "estimate" and e.get("status") == "approved" for e in estimates):
        return
    proposed = proposed or call("POST", f"/pro/jobs/{job}/estimates", pro,
                                {"kind": "estimate", "title": df.OFFERS[0][0], "amountTenge": df.OFFERS[0][2]}, statuses=(200, 201))
    call("POST", f"/booking-requests/{job}/estimates/{proposed['id']}/approve", client)


def accounts(call, tok, business, team):
    control = tok("zangar-control", df.OPERATOR, df.CONTROL_PHONE)
    partner = [p["id"] for p in call("GET", "/control/partners", control) if p.get("name") == PARTNER_NAME]
    assert len(partner) == 1, "fixture partner not found"

    # Accounts with the Pro role exist before the company knows them, so the sign-in lands in the state to capture.
    ids = {name: df.phone_account(name, phone, "pro", "Мастер", "Тест") for name, phone in (INVITED, DEACTIVATED)}

    if NAMES["invited"] not in team:
        call("POST", "/partner/specialists/invite", business, {"name": NAMES["invited"], "phone": INVITED[1]}, statuses=(201,))
    if NAMES["no_app"] not in team:
        call("POST", "/partner/specialists", business, {"name": NAMES["no_app"]}, statuses=(201,))

    off = team.get(NAMES["deactivated"]) or call("POST", "/partner/specialists", business, {"name": NAMES["deactivated"]}, statuses=(201,))
    if not off["linked"]:
        call("PUT", f"/control/partners/{partner[0]}/specialists/{off['id']}/account", control, {"memberSubject": ids[DEACTIVATED[0]]})
    if off["active"]:
        call("PUT", f"/control/specialists/{off['id']}/active", control, {"active": False})

    restricted = team.get(link.SPECIALIST_NAME)
    assert restricted and restricted["linked"], "run home-services-dev-specialist-link first"
    if not restricted["restricted"]:
        call("PUT", f"/control/specialists/{restricted['id']}/restriction", control,
             {"restricted": True, "reason": "DEV: состояние для снимка экрана", "partyNote": "Тестовое ограничение"}, statuses=(204,))

    # Every day: a day off would leave the captures without a free slot on it.
    if len(call("GET", "/partner/schedule", business)["days"]) < 7:
        call("PUT", "/partner/schedule", business, {"days": [
            {"weekday": d, "start": "09:00" if d < 6 else "10:00", "end": "21:00"} for d in range(1, 8)]})
    profile = call("GET", "/partner/profile", business)
    if not profile.get("city"):
        call("PUT", "/partner/profile", business, {
            "tradeName": profile.get("tradeName") or PARTNER_NAME, "description": profile.get("description") or "Тестовая компания DEV",
            "city": "almaty", "address": profile.get("address") or "Учебный проезд, 1 (тестовый адрес)",
            "phone": profile.get("phone") or df.BUSINESS_PHONE, "whatsapp": profile.get("whatsapp"),
        })
    print("DEV_STATE " + json.dumps({"invited": INVITED[1], "deactivated": DEACTIVATED[1], "restricted": link.PRO2_PHONE,
                                     "city": call("GET", "/partner/profile", business).get("city")}, ensure_ascii=False))


if __name__ == "__main__":
    main()
