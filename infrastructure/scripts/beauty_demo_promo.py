"""Salon promo code step of the Beauty DEV demo (ADR-025): the salon creates a code, a client applies it to a fixed-price
visit, the visit is cancelled and the code is released. ``beauty.promo_codes`` is on only for this step and is put back.
Without the right to switch flags the step is reported as skipped. Nothing is paid or sent; the code is deactivated and the
temporary client deleted."""
import datetime
import json
import secrets
import time
import urllib.error
import urllib.request
import uuid

FLAG = "beauty.promo_codes"
PERCENT = 10


def _flags(url, token, method, path, body=None):
    headers = {"Accept": "application/json", "Authorization": "Bearer " + token}
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    request = urllib.request.Request(url + "/api/v1/control/feature-flags" + path, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=240) as response:
            return response.status, json.loads(response.read())
    except urllib.error.HTTPError as error:
        return error.code, None


def run(demo, url, control, owner, salon, service):
    """``demo`` is the demo script: its expect, ok, call, free_slot, client_signin and delete_client."""
    status, rows = _flags(url, control, "GET", "")
    demo.expect(status == 200, f"flag list {status}")
    before = any(row["key"] == FLAG and row["enabled"] for row in rows)

    def switch(enabled):
        return _flags(url, control, "PUT", "/" + FLAG, {"enabled": enabled})[0]

    if before:
        return _visit_with_code(demo, owner, salon, service)
    status = switch(True)
    if status == 403:
        return {"skipped": FLAG + " is off and the DEV Control test account may not switch flags"}
    demo.expect(status == 200, f"set {FLAG}=True {status}")
    try:
        return _visit_with_code(demo, owner, salon, service)
    finally:
        status = switch(False)
        demo.expect(status == 200, f"set {FLAG}=False {status}")


def _live(demo, owner, promo):
    listed = demo.ok("GET", "/api/v1/partner/promo-codes", owner)["items"]
    return next(row["liveRedemptions"] for row in listed if row["id"] == promo)


def _visit_with_code(demo, owner, salon, service):
    now = datetime.datetime.now(datetime.timezone.utc)
    code = "SMOKE" + secrets.token_hex(4).upper()
    promo = demo.ok("POST", "/api/v1/partner/promo-codes", owner, {
        "code": code, "kind": "percent", "value": PERCENT, "totalLimit": 1,
        "startsAt": (now - datetime.timedelta(minutes=1)).isoformat(),
        "endsAt": (now + datetime.timedelta(hours=1)).isoformat()}, statuses=(201,))["id"]
    try:
        phone, tokens = demo.client_signin()
        client = tokens["access_token"]
        try:
            return _apply_and_cancel(demo, owner, client, salon, service, code, promo)
        finally:
            demo.delete_client(phone)
    finally:
        demo.ok("POST", f"/api/v1/partner/promo-codes/{promo}/deactivate", owner)


def _apply_and_cancel(demo, owner, client, salon, service, code, promo):
    quote = demo.ok("POST", "/api/v1/consumer/promo-quote", client, {"code": code, "serviceIds": [service]})
    price, discount = quote["orderAmountTenge"], quote["discountTenge"]
    demo.expect(quote["indicative"] is False and quote["funding"] == "business" and discount == price * PERCENT // 100,
                f"quote {price} {discount} {quote['funding']}")
    booked = demo.ok("POST", "/api/v1/consumer/appointments", client,
                     {"serviceId": service, "slotStart": demo.free_slot(salon, service)}, str(uuid.uuid4()), statuses=(201,))
    visit = f"/api/v1/consumer/appointments/{booked['id']}"
    try:
        for _ in range(2):
            demo.ok("PUT", visit + "/promo", client, {"code": code})
        seen = demo.ok("GET", f"/api/v1/partner/appointments/{booked['id']}", owner)
        demo.expect(seen["discountTenge"] == discount and seen["payableTenge"] == price - discount,
                    f"visit amounts {seen['discountTenge']} {seen['payableTenge']}")
        demo.expect(_live(demo, owner, promo) == 1, "applying twice must hold one use of the code")
    finally:
        demo.ok("POST", visit + "/cancel", client, {"reason": "DEV check"})
    for _ in range(10):
        if _live(demo, owner, promo) == 0:
            break
        time.sleep(2)
    demo.expect(_live(demo, owner, promo) == 0, "a cancelled visit must release the code")
    return {"discountTenge": discount, "payableTenge": price - discount, "released": True}
