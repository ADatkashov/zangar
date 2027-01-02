"""Salon promo code step of the Beauty DEV demo (ADR-025). It never writes ``beauty.promo_codes``: switching it is the
owner's decision. With the flag off it checks that codes are refused; with it on, the salon creates a code, a client
applies it to a fixed-price visit, the visit is cancelled and the code is released. Nothing is paid or sent; the code is
deactivated and the temporary client deleted."""
import datetime
import json
import secrets
import time
import urllib.error
import urllib.request
import uuid

FLAG = "beauty.promo_codes"
PERCENT = 10


def _enabled(url, token):
    request = urllib.request.Request(url + "/api/v1/control/feature-flags",
                                     headers={"Accept": "application/json", "Authorization": "Bearer " + token})
    try:
        with urllib.request.urlopen(request, timeout=240) as response:
            status, rows = response.status, json.loads(response.read())
    except urllib.error.HTTPError as error:
        status, rows = error.code, []
    return status, any(row["key"] == FLAG and row["enabled"] for row in rows)


def run(demo, url, control, owner, salon, service):
    """``demo`` is the demo script: its expect, ok, request_once, free_slot, client_signin and delete_client."""
    status, enabled = _enabled(url, control)
    demo.expect(status == 200, f"flag list {status}")
    if enabled:
        return _visit_with_code(demo, owner, salon, service)
    return _refused_when_off(demo, owner, service)


def _window():
    now = datetime.datetime.now(datetime.timezone.utc)
    return {"startsAt": (now - datetime.timedelta(minutes=1)).isoformat(),
            "endsAt": (now + datetime.timedelta(hours=1)).isoformat()}


def _draft(**extra):
    return {"code": "SMOKE" + secrets.token_hex(4).upper(), "kind": "percent", "value": PERCENT, **_window(), **extra}


def _refused(demo, method, path, token, body):
    status, answer = demo.request_once(method, path, token, body)
    code = answer.get("code") if isinstance(answer, dict) else None
    demo.expect(status == 403 and code == "feature_disabled", f"{path} with {FLAG} off -> {status} {code}")


def _refused_when_off(demo, owner, service):
    listed = demo.ok("GET", "/api/v1/partner/promo-codes", owner)
    demo.expect(listed["enabled"] is False, "the salon cabinet must report promo codes off")
    _refused(demo, "POST", "/api/v1/partner/promo-codes", owner, _draft())
    phone, tokens = demo.client_signin()
    client = tokens["access_token"]
    try:
        offered = demo.ok("GET", "/api/v1/consumer/promo-availability", client)
        demo.expect(offered["enabled"] is False, "the client must not be offered promo codes")
        _refused(demo, "POST", "/api/v1/consumer/promo-quote", client, {"code": "SMOKEOFF", "serviceIds": [service]})
    finally:
        demo.delete_client(phone)
    return {"flag": "off", "salonCreateRefused": True, "clientQuoteRefused": True}


def _live(demo, owner, promo):
    listed = demo.ok("GET", "/api/v1/partner/promo-codes", owner)["items"]
    return next(row["liveRedemptions"] for row in listed if row["id"] == promo)


def _visit_with_code(demo, owner, salon, service):
    draft = _draft(totalLimit=1)
    code = draft["code"]
    promo = demo.ok("POST", "/api/v1/partner/promo-codes", owner, draft, statuses=(201,))["id"]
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
