"""The curated blocks of the DEV Client Home, made through the Control API exactly as an operator would: one seasonal collection
and one special offer for Almaty. Needs the demo services (modes `seed` and `services`). Running it again updates the same two records.
`d` is the dev_demo module: it provides the Keycloak and API helpers."""
import datetime, json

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


def run(d):
    u = d.find_partner(); d.expect(u, "no demo partner: run seed first")
    partner = d.partner_login(u)
    ctrl = d.kc.create_user("hs-control", roles=("control",))
    try:
        control = d.kc.tokens("zangar-control", ctrl)["access_token"]
        print("DEMO_RESULT", json.dumps(apply(d, control, partner, datetime.datetime.now(datetime.timezone.utc))))
    finally:
        d.kc.delete_user(ctrl)
