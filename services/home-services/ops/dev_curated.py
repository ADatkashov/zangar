"""The curated blocks of the DEV Client Home, made through the Control API exactly as an operator would: one seasonal collection
and one special offer for Almaty. Needs the demo services (modes `seed` and `services`). Running it again updates the same two records.
`d` is the dev_demo module: it provides the Keycloak and API helpers."""
import datetime, json, types

SEASONAL = ("Обслуживание кондиционера", "Мытьё окон")
OFFER_SERVICE, PERCENT, DAYS = "Установка кондиционера", 10, 60
AGREEMENT = "DEV demo: тестовая скидка демо-партнёра, не настоящая договорённость"


def demo_services(d, partner):
    s, mine = d.call("GET", "/api/v1/partner/services", partner); d.expect(s == 200, f"own offers {s}")
    by_title = {x.get("title"): x["id"] for x in mine if x.get("active", True)}
    missing = [t for t in (*SEASONAL, OFFER_SERVICE) if t not in by_title]
    d.expect(not missing, f"run the `services` mode first, missing: {missing}")
    return by_title


def make_price_fixed(d, partner, oid):
    """A discount applies to a fixed price only; texts and the price itself stay as the `services` mode set them."""
    _cat, title, summary, _price, _ptype, _asset, ten, tkk, sen, skk = next(x for x in d.SERVICES if x[1] == OFFER_SERVICE)
    s, r = d.call("PUT", f"/api/v1/partner/services/{oid}/content", partner,
                  {"titleKk": tkk, "titleEn": ten, "summaryKk": skk, "summaryEn": sen, "priceType": "fixed", "warrantyMonths": None, "works": []})
    d.expect(s == 204, f"content {title} ({summary}) {s} {r}")


def apply(d, control, partner, now):
    """Creates or updates the collection and the offer; returns what was written."""
    ids = demo_services(d, partner)
    window = {"startsAt": (now - datetime.timedelta(days=1)).isoformat(), "endsAt": (now + datetime.timedelta(days=DAYS)).isoformat()}
    base = "/api/v1/control/home"
    s, collections = d.call("GET", f"{base}/collections", control); d.expect(s == 200, f"collections {s}")
    have = [c for c in collections if c["section"] == "seasonal" and c["city"] == "almaty"]
    body = {"section": "seasonal", "city": "almaty", "active": True, "sortOrder": 100, "serviceIds": [ids[t] for t in SEASONAL], **window}
    s, saved = d.call("PUT" if have else "POST", f"{base}/collections" + (f"/{have[0]['id']}" if have else ""), control, body)
    d.expect(s in (200, 201), f"collection {s} {saved}")
    service = ids[OFFER_SERVICE]
    make_price_fixed(d, partner, service)
    s, offers = d.call("GET", f"{base}/offers", control); d.expect(s == 200, f"offers {s}")
    old = [o for o in offers if o["serviceId"] == service]
    body = {"serviceId": service, "percent": PERCENT, "active": True, "sortOrder": 100, "partnerAgreement": AGREEMENT, **window}
    s, offer = d.call("PUT" if old else "POST", f"{base}/offers" + (f"/{old[0]['id']}" if old else ""), control, body)
    d.expect(s in (200, 201), f"offer {s} {offer}")
    return {"collection": saved["id"], "offer": offer["id"], "price": [offer["basePrice"], offer["discountedPrice"]], "live": offer["live"]}


def operator_token(d, fixtures):
    """Control operations need an operator permission (ADR-016), so this signs in as the DEV Control test account the owner
    granted super_admin, the same way dev_device_fixtures does. Nothing is changed in Identity and the test code is not printed."""
    d.expect(d.kc.REALM == "zangar-dev", "DEV realm only")
    d.expect(fixtures.CONTROL_PHONE in fixtures.render_var("ZANGAR_OTP_TEST_NUMBERS").split(","), "run the device fixtures first")
    d.expect(fixtures.account_by_name(fixtures.OPERATOR), "no DEV Control fixture account: run the device fixtures first")
    code = fixtures.render_var("ZANGAR_OTP_TEST_CODE")
    previous = getattr(d.kc, "sms_code", None)
    d.kc.sms_code = lambda _phone: code
    try:
        return d.kc.tokens("zangar-control", {"username": fixtures.OPERATOR, "phone": fixtures.CONTROL_PHONE})["access_token"]
    finally:
        d.kc.sms_code = previous  # other sign-ins of the run keep their own SMS source


def control_token(kc):
    """operator_token for the other DEV scripts; needs SID and RENDER_API_KEY to read the fixture test code."""
    import dev_device_fixtures

    def expect(condition, message):
        assert condition, message

    return operator_token(types.SimpleNamespace(kc=kc, expect=expect), dev_device_fixtures)


def run(d):
    u = d.find_partner(); d.expect(u, "no demo partner: run seed first")
    partner = d.partner_login(u)
    import dev_device_fixtures

    control = operator_token(d, dev_device_fixtures)  # after partner_login: both set the SMS code source
    print("DEMO_RESULT", json.dumps(apply(d, control, partner, datetime.datetime.now(datetime.timezone.utc))))
