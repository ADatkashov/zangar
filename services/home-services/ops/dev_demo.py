"""DEV demo data for the device check (Samsung). NOT a test: it leaves one partner and one offer in the shared DEV Keycloak/DB on purpose.
modes (env DEMO_MODE):
  seed    create the demo partner user (kept) + onboard it through a temporary `control` user (deleted) + one Almaty offer (kept).
          Idempotent: an existing demo partner / an existing active demo offer is reused, nothing is duplicated.
  catalog upload and verify category covers and exercise search and category filtering.
  confirm confirm every PENDING booking request of the demo partner (so the phone can show `confirmed`), by ID, nothing else.
  details fill the service details of the demo "Установка смесителя" (run `home` first): localised texts, price type, warranty, included works,
          gallery, one linked demo specialist. Idempotent; creates no reviews (the screen shows its no-reviews state until real ones exist).
  retire  deactivate the demo partner's active offers (soft, by ID; the runtime role has no DELETE).
Env as in dev_smoke.py: HS_URL KC_URL KC_REALM KC_ADMIN_USER KC_ADMIN_PASSWORD DEV_EDGE_SECRET. Prints no secrets."""
import json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path
sys.path.insert(0, os.path.dirname(__file__))
import dev_smoke as sm  # noqa: E402

kc, ds, call, expect = sm.kc, sm.ds, sm.call, sm.expect
PREFIX = "hs-demo-partner"
TITLE = "[DEV demo] Home cleaning"


def wait_ready():
    s = 0
    for _ in range(300):
        try:
            s, _b = call("GET", "/actuator/health/readiness", timeout=60)
            if s == 200: return
        except Exception:
            s = 0
        time.sleep(3)
    raise AssertionError("Home Services never became ready")


def find_partner():
    s, users = kc.adm("GET", f"/users?search={PREFIX}&max=20")
    expect(s == 200, f"user search {s}")
    mine = [u for u in users if u.get("username", "").startswith(PREFIX)]
    expect(len(mine) <= 1, "more than one demo partner user: refusing to guess, clean up by hand")
    return mine[0] if mine else None


def _last_code(phone):
    s, b, _h = kc.http("GET", f"{kc.BASE}/zangar-test-sms/last?phone={urllib.parse.quote(phone)}", headers={"Authorization": "Bearer " + kc.admin_token()})
    m = re.search(r"(\d{6})", json.loads(b)["text"]) if s == 200 else None
    return m.group(1) if m else None


def partner_login(u):
    phone = (u.get("attributes", {}).get("phone_number") or [None])[0]
    expect(phone, "demo partner has no phone attribute")
    before = _last_code(phone)   # the demo partner is a REUSED user: its previous fake SMS is still "the last one", so wait for a different code

    def fresh(phone_, wait=5):
        for _ in range(40):
            c = _last_code(phone_)
            if c and c != before: return c
            time.sleep(0.5)
        # The identity service may hand out the still-valid code of an earlier login instead of sending a new SMS: use the last one.
        c = _last_code(phone_)
        if c: return c
        raise AssertionError("no fake SMS for the demo partner")
    kc.sms_code = fresh
    return kc.tokens("zangar-business", {"username": u["username"], "phone": phone})["access_token"]


def seed():
    created = None
    u = find_partner()
    if u is None:
        created = kc.create_user(PREFIX, roles=("business",))   # keeps its phone: sign-in is by phone OTP (fake SMS provider on DEV)
        u = {"id": created["id"], "username": created["username"], "attributes": {"phone_number": [created["phone"]]}}
    p = partner_login(u)
    sub = kc.verify(p)["sub"]
    if created:
        ctrl = kc.create_user("hs-control", roles=("control",))   # DEV Control signs in by phone/SMS since #134
        try:
            c = kc.tokens("zangar-control", ctrl)["access_token"]
            kc.verify(c, audience="zangar-control-api")
            s, body = call("POST", "/api/v1/control/partners", c, {"name": "DEV demo partner", "memberSubject": sub})
            expect(s == 201, f"partner onboarding failed: {s} {body}")
        finally:
            kc.delete_user(ctrl)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s} {mine}")
    active = [x for x in mine if x.get("title") == TITLE and x.get("active", True)]
    if active:
        offer = active[0]["id"]; print("DEMO_OFFER reused", offer)
    else:
        s, svc = call("POST", "/api/v1/partner/services", p, {"city": "almaty", "title": TITLE, "summary": "Demo offer for the device check",
                      "priceFrom": 15000, "masterName": "Demo Master", "included": ["Supplies"], "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60})
        expect(s == 201, f"offer create {s} {svc}"); offer = svc["id"]; print("DEMO_OFFER created", offer)
    s, cat = call("GET", "/api/v1/services?city=almaty", p)
    print("DEMO_RESULT", json.dumps({"partner_user": u["username"], "partner_created": bool(created), "offer": offer, "in_almaty_catalog": any(x["id"] == offer for x in cat)}))


HOME_OFFERS = [("Установка смесителя", 6000, "faucet", "Сантехника"), ("Монтаж освещения", 5000, "lamp", "Электрика")]
BANNER = "3f1c0002-0000-4000-8000-000000000001"
HERE = os.path.dirname(os.path.abspath(__file__))


def _upload(token, base, ident, jpeg):
    """Two-step cover upload: ask for a URL, PUT the bytes, confirm. Idempotent (re-uploading replaces the cover)."""
    spec = {"contentType": "image/jpeg", "sizeBytes": len(jpeg)}
    s, r = call("POST", f"{base}/{ident}/image", token, spec); expect(s == 200, f"image url {s} {r}")
    rev = r["revision"]
    expect(sm.put_object(r["uploadUrl"], jpeg, "image/jpeg") in (200, 201, 204), "cover PUT failed")
    s, r = call("POST", f"{base}/{ident}/image/confirm", token, {**spec, "revision": rev}); expect(s == 204 or s == 200, f"image confirm {s} {r}")


def home():
    """Seeds what the Client Home shows: two featured Almaty services with cover images. The Control banner image (illustration only; the text and button stay live widgets) is uploaded too.
    Idempotent: reuses offers by title, re-uploads the covers. Needs the demo partner (run seed first) and a Control user (temporary)."""
    u = find_partner(); expect(u, "no demo partner: run seed first")
    p = partner_login(u)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s}")
    ctrl = kc.create_user("hs-control", roles=("control",))   # DEV Control signs in by phone/SMS since #134
    out = []
    try:
        c = kc.tokens("zangar-control", ctrl)["access_token"]
        s, categories = call("GET", "/api/v1/control/categories", c); expect(s == 200, f"categories {s}")
        by_title = {x.get("titleRu"): x["id"] for x in categories}
        for title, price, asset, cat_title in HOME_OFFERS:
            have = [x for x in mine if x.get("title") == title and x.get("active", True)]
            if have: oid = have[0]["id"]
            else:
                s, svc = call("POST", "/api/v1/partner/services", p, {"city": "almaty", "title": title, "summary": title, "priceFrom": price, "masterName": "DEV demo",
                              "included": [], "categoryId": by_title.get(cat_title), "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60})
                expect(s == 201, f"offer {s} {svc}"); oid = svc["id"]
            s, r = call("PUT", f"/api/v1/control/services/{oid}/featured", c, {"featured": True}); expect(s == 204, f"featured {s} {r}")
            with open(os.path.join(HERE, "seed", asset + ".jpg"), "rb") as f: _upload(p, "/api/v1/partner/services", oid, f.read())
            out.append({"title": title, "id": oid})
        with open(os.path.join(HERE, "seed", "banner.jpg"), "rb") as f: _upload(c, "/api/v1/control/banners", BANNER, f.read())
    finally:
        kc.delete_user(ctrl)
    print("DEMO_RESULT", json.dumps({"home_offers": out}))


def catalog():
    """Publish the DEV category covers through the same API used for other catalog images."""
    ctrl = kc.create_user("hs-control", roles=("control",))
    try:
        consumer = kc.create_user("hs-catalog-client", roles=("consumer",))
        try:
            control = kc.tokens("zangar-control", ctrl)["access_token"]
            client = kc.tokens("zangar-client", consumer)["access_token"]

            def read_categories():
                status, page = call("GET", "/api/v1/me/catalog/categories?city=almaty&size=100", client)
                expect(status == 200 and not page["hasMore"], f"category seed catalog response {status}")
                return {item["slug"]: item for item in page["items"]}

            def image_matches(item, expected):
                if not item.get("imageUrl"):
                    return False
                try:
                    with urllib.request.urlopen(item["imageUrl"], timeout=30) as response:
                        return response.read(len(expected) + 1) == expected
                except urllib.error.HTTPError as error:
                    if error.code in (403, 404):
                        return False
                    raise RuntimeError(f"Category cover read failed: HTTP {error.code}") from None
                except urllib.error.URLError:
                    raise RuntimeError("Category cover read failed") from None

            current = read_categories()
            assets = {asset.stem.removeprefix("category-"): asset.read_bytes()
                      for asset in sorted((Path(HERE) / "seed").glob("category-*.jpg"))}
            expect(len(assets) == 9 and assets.keys() <= current.keys(), "Missing DEV category or cover asset")
            for slug, jpeg in assets.items():
                item = current[slug]
                if not image_matches(item, jpeg):
                    _upload(control, "/api/v1/control/categories", item["id"], jpeg)

            current = read_categories()
            for slug, jpeg in assets.items():
                expect(image_matches(current[slug], jpeg), f"Category cover verification failed for {slug}")
            status, page = call("GET", "/api/v1/me/catalog/categories?city=almaty&lang=ru&query=plumb", client)
            expect(status == 200 and [item["slug"] for item in page["items"]] == ["plumbing"], "Catalog search smoke failed")
            plumbing_id = current["plumbing"]["id"]
            status, page = call("GET", f"/api/v1/me/catalog/categories?city=almaty&categoryId={plumbing_id}", client)
            expect(status == 200 and [item["slug"] for item in page["items"]] == ["plumbing"], "Catalog filter smoke failed")
            print("DEMO_RESULT", json.dumps({"catalog_images_verified": len(assets), "search": "ok", "filter": "ok"}))
        finally:
            kc.delete_user(consumer)
    finally:
        kc.delete_user(ctrl)

DETAILS_TITLE = "Установка смесителя"
DETAILS_CONTENT = {
    "titleKk": "Араластырғышты орнату", "titleEn": "Faucet installation",
    "summaryKk": "Араластырғыштарды орнату, ауыстыру және қосу", "summaryEn": "Installation, replacement and connection of faucets",
    "priceType": "from", "warrantyMonths": 12,
    "works": [
        {"titleRu": "Демонтаж старого смесителя", "titleKk": "Ескі араластырғышты бөлшектеу", "titleEn": "Removal of the old faucet"},
        {"titleRu": "Установка и подключение нового", "titleKk": "Жаңасын орнату және қосу", "titleEn": "Installation and connection of the new one"},
        {"titleRu": "Проверка на протечки", "titleKk": "Ағып кетуін тексеру", "titleEn": "Leak check"},
        {"titleRu": "Уборка рабочего места", "titleKk": "Жұмыс орнын жинау", "titleEn": "Cleaning of the work area"},
    ],
}
DETAILS_SUMMARY_RU = "Установка, замена и подключение смесителей"
MASTER_NAME = "Алмат Сериков"   # DEV test specialist: a synthetic person, not a real one


def _upload_to(token, path, jpeg):
    """Two-step upload to `path` (.../image or .../gallery or .../photo): ask for a URL, PUT the bytes, confirm."""
    spec = {"contentType": "image/jpeg", "sizeBytes": len(jpeg)}
    s, r = call("POST", path, token, spec); expect(s == 200, f"upload url {s} {r}")
    expect(sm.put_object(r["uploadUrl"], jpeg, "image/jpeg") in (200, 201, 204), "PUT failed")
    s, r = call("POST", path + "/confirm", token, {**spec, "revision": r["revision"]}); expect(s in (200, 204), f"confirm {s} {r}")


def details():
    u = find_partner(); expect(u, "no demo partner: run seed first")
    p = partner_login(u)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s}")
    have = [x for x in mine if x.get("title") == DETAILS_TITLE and x.get("active", True)]
    expect(len(have) == 1, "run DEMO_MODE=home first: the demo service is missing or duplicated")
    oid = have[0]["id"]
    if have[0].get("summary") != DETAILS_SUMMARY_RU:   # full-replacement update that keeps every other stored field
        v = have[0]
        s, r = call("PUT", f"/api/v1/partner/services/{oid}", p, {"title": v["title"], "summary": DETAILS_SUMMARY_RU, "priceFrom": v["priceFrom"],
                    "masterName": v["master"]["name"], "included": v.get("included") or [], "workStart": v["hours"]["start"], "workEnd": v["hours"]["end"],
                    "slotMinutes": v["slotMinutes"], "categoryId": v.get("categoryId")})
        expect(s == 200, f"summary {s} {r}")
    s, r = call("PUT", f"/api/v1/partner/services/{oid}/content", p, DETAILS_CONTENT); expect(s == 204, f"content {s} {r}")

    s, team = call("GET", "/api/v1/partner/specialists", p); expect(s == 200, f"specialists {s}")
    found = [x for x in team if x["name"] == MASTER_NAME]
    if found: sid = found[0]["id"]
    else:
        s, r = call("POST", "/api/v1/partner/specialists", p, {"name": MASTER_NAME}); expect(s == 201, f"specialist {s} {r}"); sid = r["id"]
    s, r = call("PUT", f"/api/v1/partner/specialists/{sid}/profile", p, {"specialtyRu": "Сантехник", "specialtyKk": "Сантехник", "specialtyEn": "Plumber", "experienceYears": 5})
    expect(s == 204, f"profile {s} {r}")
    s, r = call("PUT", f"/api/v1/partner/services/{oid}/specialists/{sid}", p); expect(s == 204, f"link {s} {r}")

    consumer = kc.create_user("hs-details-client", roles=("consumer",))
    try:
        ctrl = kc.create_user("hs-control", roles=("control",))
        try:
            client = kc.tokens("zangar-client", consumer)["access_token"]
            control = kc.tokens("zangar-control", ctrl)["access_token"]
            s, r = call("PUT", f"/api/v1/control/specialists/{sid}/verification", control, {"verified": True}); expect(s == 204, f"verify {s} {r}")
            s, d = call("GET", f"/api/v1/me/catalog/services/{oid}?city=almaty&lang=ru", client); expect(s == 200, f"details {s} {d}")
            wanted = sorted((Path(HERE) / "seed").glob("faucet-gallery-*.jpg"))
            expect(len(wanted) == 3, "missing gallery assets")
            # Count only real gallery uploads: before the first one the details response shows the legacy cover as a single stand-in image.
            stored = len([g for g in d["gallery"] if g["available"] and "/gallery/" in g["url"].split("?")[0]])
            for img in wanted[stored:]:
                _upload_to(p, f"/api/v1/partner/services/{oid}/gallery", img.read_bytes())
            s, d = call("GET", f"/api/v1/me/catalog/services/{oid}?city=almaty&lang=ru", client); expect(s == 200, f"details {s} {d}")
            expect(len([g for g in d["gallery"] if g["available"]]) == 3, "gallery not complete")
            for g in d["gallery"]:
                with urllib.request.urlopen(g["url"], timeout=30) as response:
                    expect(response.read(2) == b"\xff\xd8", "gallery image is not a JPEG")
            expect(d["specialist"] and d["specialist"]["name"] == "Алмат С.", "master missing")
            expect(len(d["included"]) == 4 and d["price"]["amount"] == 6000, "content mismatch")
            s, k = call("GET", f"/api/v1/me/catalog/services/{oid}?city=almaty&lang=kk", client); expect(s == 200 and k["title"] == "Араластырғышты орнату", "kk title")
            print("DEMO_RESULT", json.dumps({"details_offer": oid, "gallery": len(d["gallery"]), "included": len(d["included"]), "specialist": d["specialist"]["name"], "kk": "ok"}))
        finally:
            kc.delete_user(ctrl)
    finally:
        kc.delete_user(consumer)


def confirm():
    u = find_partner(); expect(u, "no demo partner: run seed first")
    p = partner_login(u)
    s, pend = call("GET", "/api/v1/partner/booking-requests?status=pending", p); expect(s == 200, f"pending {s} {pend}")
    done = []
    for b in pend:
        s, r = call("POST", f"/api/v1/partner/booking-requests/{b['id']}/confirm", p)
        expect(s == 200 and r["status"] == "confirmed", f"confirm {b['id']}: {s} {r}"); done.append(b["id"])
    print("DEMO_RESULT", json.dumps({"confirmed": done}))


def retire():
    u = find_partner(); expect(u, "no demo partner")
    p = partner_login(u)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s}")
    out = []
    for x in mine:
        if x.get("title") == TITLE and x.get("active", True):
            st, _b = call("POST", f"/api/v1/partner/services/{x['id']}/deactivate", p); out.append({"id": x["id"], "status": st})
    print("DEMO_RESULT", json.dumps({"deactivated": out}))


if __name__ == "__main__":
    ds._install_header_and_tolerant_admin()
    wait_ready()
    {"seed": seed, "home": home, "catalog": catalog, "details": details, "confirm": confirm, "retire": retire}[os.environ["DEMO_MODE"]]()
