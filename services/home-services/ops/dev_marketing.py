"""Marketing checks of the Home Services DEV smoke: consents, Control read access and a business-funded promo code on a
Direct Payment order. Promo codes are switched on for the run and put back to what they were."""
import datetime as dt
import secrets

import dev_marketing_center

PROMO_FLAG = "marketing.promo_codes"


def _expect(condition, message):
    if not condition:
        raise AssertionError(message)


def _consents(call, step, tokens):
    """Each audience turns its own marketing push on and off again; one audience's consent does not reach another."""
    paths = {"client": "/api/v1/me/marketing/consent", "pro": "/api/v1/pro/marketing/consent",
             "business": "/api/v1/partner/marketing/consent"}
    for name, path in paths.items():
        _expect(call("GET", path)[0] == 401, f"anonymous {name} consent must be 401")
        s, now = call("GET", path, tokens[name])
        _expect(s == 200, f"{name} consent {s} {now}")
        s, on = call("PUT", path, tokens[name], {"push": True})
        _expect(s == 200 and on["push"] is True, f"{name} opt in {s} {on}")
        s, off = call("PUT", path, tokens[name], {"push": False})
        _expect(s == 200 and off["push"] is False, f"{name} opt out {s} {off}")
    s, _ = call("GET", paths["pro"], tokens["client"])
    _expect(s == 403, f"a client must not read specialist consent {s}")
    for path in ("/api/v1/control/marketing/consent/stats", "/api/v1/control/marketing/audiences"):
        s, body = call("GET", path, tokens["control"])
        _expect(s == 200, f"control {path} {s} {body}")
        _expect(call("GET", path, tokens["client"])[0] == 403, f"client on {path} must be 403")
    step("marketing_consents", audiences=sorted(paths))


def _flag(call, control, key):
    s, flags = call("GET", "/api/v1/control/marketing/flags", control)
    _expect(s == 200, f"marketing flags {s} {flags}")
    return any(f["key"] == key and f["enabled"] for f in flags)


def _set_flag(call, control, key, enabled):
    s, body = call("PUT", f"/api/v1/control/marketing/flags/{key}", control, {"enabled": enabled})
    _expect(s == 200 and body["enabled"] is enabled, f"set {key}={enabled} {s} {body}")


def _promo(call, step, tokens, service_id, day):
    client, business = tokens["client"], tokens["business"]
    # A code applies only to an agreed price: a "from" offer has none until an estimate is approved, a fixed one has it at once.
    s, body = call("PUT", f"/api/v1/partner/services/{service_id}/content", business, {"priceType": "fixed", "works": []})
    _expect(s in (200, 204), f"fixed price for the promo offer {s} {body}")
    s, slots = call("GET", f"/api/v1/services/{service_id}/slots?date={day}", client)
    free = [x["start"] for x in slots if x["available"]] if s == 200 else []
    _expect(free, f"no free slot for the promo order {s} {slots}")
    now = dt.datetime.now(dt.timezone.utc)
    code = "SMOKE" + secrets.token_hex(4).upper()
    s, promo = call("POST", "/api/v1/partner/marketing/promos", business, {
        "code": code, "kind": "percent", "value": 10, "startsAt": (now - dt.timedelta(hours=1)).isoformat(),
        "endsAt": (now + dt.timedelta(hours=2)).isoformat(), "totalLimit": 1, "perUserLimit": 1})
    _expect(s == 201 and promo["fundingSource"].lower() == "business", f"partner promo {s} {promo}")
    order = None
    try:
        s, quote = call("POST", "/api/v1/me/marketing/promo/quote", client, {"code": code, "serviceId": service_id})
        _expect(s == 200 and quote["discountTenge"] == quote["orderAmountTenge"] // 10, f"quote {s} {quote}")
        _expect(quote["indicative"] is False, f"a fixed price gives a final discount {quote}")
        _expect(quote["platformFundedTenge"] == 0 and quote["partnerFundedTenge"] == quote["discountTenge"],
                f"the business funds the whole discount {quote}")
        s, order = call("POST", "/api/v1/booking-requests", client,
                        {"serviceId": service_id, "slot": free[0], "street": "Abay Ave 1", "apartment": "12"},
                        "dev-" + secrets.token_hex(8))
        _expect(s == 201, f"promo order {s} {order}")
        path = f"/api/v1/me/marketing/orders/{order['id']}/promo"
        for attempt in (1, 2):  # applying the same code again must not reserve it twice
            s, applied = call("POST", path, client, {"code": code}, "dev-promo-" + order["id"])
            _expect(s == 200 and applied["discountTenge"] == quote["discountTenge"], f"apply #{attempt} {s} {applied}")
        s, mine = call("GET", "/api/v1/me/orders", client)
        cards = mine if isinstance(mine, list) else mine.get("items", [])
        _expect(s == 200 and any(o["id"] == order["id"] and o["discountTenge"] == quote["discountTenge"] for o in cards),
                f"the order must show the discount {s}")
        s, used = call("GET", f"/api/v1/partner/marketing/promos/{promo['id']}/redemptions", business)
        _expect(s == 200 and [u["status"] for u in used] == ["reserved"], f"one reservation {s} {used}")
        s, _ = call("DELETE", path, client)
        _expect(s == 204, f"release {s}")
        s, used = call("GET", f"/api/v1/partner/marketing/promos/{promo['id']}/redemptions", business)
        _expect(s == 200 and [u["status"] for u in used] == ["released"], f"released {s} {used}")
        step("marketing_promo", funding="business", discount_tenge=quote["discountTenge"], order=order["id"])
    finally:
        if order and order.get("id"):
            call("POST", f"/api/v1/booking-requests/{order['id']}/cancel", client)
        call("POST", f"/api/v1/partner/marketing/promos/{promo['id']}/deactivate", business)


def run(call, step, tokens, service_id, day):
    """``tokens``: client, business, pro and control access tokens of this smoke run."""
    _consents(call, step, tokens)
    control = tokens["control"]
    before = _flag(call, control, PROMO_FLAG)
    _set_flag(call, control, PROMO_FLAG, True)
    try:
        _promo(call, step, tokens, service_id, day)
    finally:
        _set_flag(call, control, PROMO_FLAG, before)
    if not before:
        s, body = call("POST", "/api/v1/me/marketing/promo/quote", tokens["client"], {"code": "SMOKEOFF", "serviceId": service_id})
        _expect(s == 404 and body["code"] == "feature_disabled", f"promo codes must be off again {s} {body}")
    dev_marketing_center.run(call, step, control, _flag, _set_flag)
