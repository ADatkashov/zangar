"""DEV demo data for the device check (Samsung). NOT a test: it leaves one partner and one offer in the shared DEV Keycloak/DB on purpose.
modes (env DEMO_MODE):
  seed    create the demo partner user (kept) + onboard it through a temporary `control` user (deleted) + one Almaty offer (kept).
          Idempotent: an existing demo partner / an existing active demo offer is reused, nothing is duplicated.
  catalog upload and verify category covers and exercise search and category filtering.
  confirm confirm every PENDING booking request of the demo partner (so the phone can show `confirmed`), by ID, nothing else.
  details fill the service details of the demo "Установка смесителя" (run `home` first): localised texts, price type, warranty, included works,
          gallery, one linked demo specialist. Idempotent; creates no reviews (the screen shows its no-reviews state until real ones exist).
  services    the catalog content: several concrete services in every main category (each with a photo, texts in three languages and a price).
              Idempotent: an existing active service of the same title is reused and its content and cover are re-applied.
  faucet_reset deactivate the demo "Установка смесителя" so that `home` + `details` build it again with a fresh gallery (DEV cannot delete gallery images).
  curated     one seasonal collection and one special offer through the Control API (dev_curated.py; run `services` first).
  promo_on / promo_off  switch marketing.promo_codes through the Control API (owner-approved for DEV 2027-01-01).
  retire  deactivate the demo partner's active offers (soft, by ID; the runtime role has no DELETE).
Env as in dev_smoke.py: HS_URL KC_URL KC_REALM KC_ADMIN_USER KC_ADMIN_PASSWORD DEV_EDGE_SECRET. Prints no secrets."""
import json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path
sys.path.insert(0, os.path.dirname(__file__))
import dev_curated  # noqa: E402
import dev_marketing  # noqa: E402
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
        c = dev_curated.control_token(kc)
        kc.verify(c, audience="zangar-control-api")
        s, body = call("POST", "/api/v1/control/partners", c, {"name": "DEV demo partner", "memberSubject": sub})
        expect(s == 201, f"partner onboarding failed: {s} {body}")
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s} {mine}")
    categorize(p, mine)
    active = [x for x in mine if x.get("title") == TITLE and x.get("active", True)]
    if active:
        offer = active[0]["id"]; print("DEMO_OFFER reused", offer)
    else:
        s, svc = call("POST", "/api/v1/partner/services", p, {"city": "almaty", "title": TITLE, "summary": "Demo offer for the device check", "categoryId": CLEANING,
                      "priceFrom": 15000, "masterName": "Demo Master", "included": ["Supplies"], "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60})
        expect(s == 201, f"offer create {s} {svc}"); offer = svc["id"]; print("DEMO_OFFER created", offer)
    s, cat = call("GET", "/api/v1/services?city=almaty", p)
    print("DEMO_RESULT", json.dumps({"partner_user": u["username"], "partner_created": bool(created), "offer": offer, "in_almaty_catalog": any(x["id"] == offer for x in cat)}))


# Categories seeded by migration V13.
PLUMBING = "3f1c0001-0000-4000-8000-000000000002"
CLEANING = "3f1c0001-0000-4000-8000-000000000003"
REPAIR = "3f1c0001-0000-4000-8000-000000000004"


def categorize(partner_token, mine):
    """Services created before a category was required stay hidden from the category catalogue: give each one a category.
    A full update through the partner API that keeps every stored field."""
    for v in mine:
        if v.get("categoryId") or v.get("archived"):
            continue
        category = PLUMBING if v.get("title") == "Установка смесителя" else CLEANING if v.get("title") == TITLE else REPAIR
        s, r = call("PUT", f"/api/v1/partner/services/{v['id']}", partner_token, {
            "title": v["title"], "summary": v["summary"], "priceFrom": v["priceFrom"], "masterName": v["master"]["name"],
            "included": v.get("included") or [], "workStart": v["hours"]["start"], "workEnd": v["hours"]["end"],
            "slotMinutes": v["slotMinutes"], "categoryId": category, "serviceType": v.get("serviceType"), "visitFee": v.get("visitFee")})
        expect(s == 200, f"categorize {v['id']} {s} {r}")
        print("DEMO_CATEGORIZED", v["id"], category)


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
    Idempotent: reuses offers by title, re-uploads the covers. Needs the demo partner (run seed first) and the granted DEV Control fixture account."""
    u = find_partner(); expect(u, "no demo partner: run seed first")
    p = partner_login(u)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s}")
    out = []
    c = dev_curated.control_token(kc)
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
    print("DEMO_RESULT", json.dumps({"home_offers": out}))


def catalog():
    """Publish the DEV category covers through the same API used for other catalog images."""
    consumer = kc.create_user("hs-catalog-client", roles=("consumer",))
    try:
        control = dev_curated.control_token(kc)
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
        client = kc.tokens("zangar-client", consumer)["access_token"]
        control = dev_curated.control_token(kc)
        s, r = call("PUT", f"/api/v1/control/specialists/{sid}/verification", control, {"verified": True}); expect(s == 204, f"verify {s} {r}")
        s, d = call("GET", f"/api/v1/me/catalog/services/{oid}?city=almaty&lang=ru", client); expect(s == 200, f"details {s} {d}")
        wanted = sorted((Path(HERE) / "seed").glob("faucet-gallery-*.jpg"))
        expect(len(wanted) >= 3, "missing gallery assets")
        # Count only real gallery uploads: before the first one the details response shows the legacy cover as a single stand-in image.
        stored = len([g for g in d["gallery"] if g["available"] and "/gallery/" in g["url"].split("?")[0]])
        for img in wanted[stored:]:
            _upload_to(p, f"/api/v1/partner/services/{oid}/gallery", img.read_bytes())
        s, d = call("GET", f"/api/v1/me/catalog/services/{oid}?city=almaty&lang=ru", client); expect(s == 200, f"details {s} {d}")
        expect(len([g for g in d["gallery"] if g["available"]]) == len(wanted), "gallery not complete")
        portrait = Path(HERE) / "seed" / "master-almat.jpg"
        if portrait.exists() and not (d["specialist"] or {}).get("photoUrl"):
            _upload_to(p, f"/api/v1/partner/specialists/{sid}/photo", portrait.read_bytes())
            s, d = call("GET", f"/api/v1/me/catalog/services/{oid}?city=almaty&lang=ru", client); expect(s == 200, f"details {s} {d}")
        for g in d["gallery"]:
            with urllib.request.urlopen(g["url"], timeout=30) as response:
                expect(response.read(2) == b"\xff\xd8", "gallery image is not a JPEG")
        expect(d["specialist"] and d["specialist"]["name"] == "Алмат С.", "master missing")
        expect(len(d["included"]) == 4 and d["price"]["amount"] == 6000, "content mismatch")
        s, k = call("GET", f"/api/v1/me/catalog/services/{oid}?city=almaty&lang=kk", client); expect(s == 200 and k["title"] == "Араластырғышты орнату", "kk title")
        print("DEMO_RESULT", json.dumps({"details_offer": oid, "gallery": len(d["gallery"]), "included": len(d["included"]), "specialist": d["specialist"]["name"], "kk": "ok"}))
    finally:
        kc.delete_user(consumer)


# (category title prefix, title RU, summary RU, price, price type, asset, title EN, title KK, summary EN, summary KK)
SERVICES = [
    ("Сантехника", "Установка унитаза", "Монтаж и подключение унитаза", 15000, "from", "toilet", "Toilet installation", "Унитазды орнату", "Mounting and connecting a toilet", "Унитазды орнату және қосу"),
    ("Сантехника", "Ремонт смесителя", "Устранение протечек, замена деталей", 3000, "from", "faucet-repair", "Faucet repair", "Араластырғышты жөндеу", "Fixing leaks, replacing parts", "Ағып кетуді жою, бөлшектерді ауыстыру"),
    ("Сантехника", "Установка бойлера", "Монтаж и подключение водонагревателя", 20000, "from", "boiler", "Water heater installation", "Бойлерді орнату", "Mounting and connecting a water heater", "Су жылытқышты орнату және қосу"),
    ("Электрика", "Установка розеток", "Монтаж новых розеток и подключение", 3000, "from", "socket", "Socket installation", "Розеткаларды орнату", "Mounting and connecting new sockets", "Жаңа розеткаларды орнату және қосу"),
    ("Электрика", "Замена выключателей", "Демонтаж старых и установка новых выключателей", 2500, "from", "switch", "Switch replacement", "Ажыратқыштарды ауыстыру", "Removing old and fitting new switches", "Ескі ажыратқыштарды алып, жаңасын орнату"),
    ("Электрика", "Диагностика электропроводки", "Проверка, поиск неисправностей и рекомендации", 7000, "after_diagnostics", "wiring", "Wiring diagnostics", "Электр сымын диагностикалау", "Checks, fault search and advice", "Тексеру, ақауды іздеу және кеңес"),
    ("Ремонт", "Покраска стен", "Подготовка, покраска и финишная отделка стен", 4000, "from", "paint", "Wall painting", "Қабырғаларды сырлау", "Preparation, painting and finishing of walls", "Қабырғаларды дайындау, сырлау және әрлеу"),
    ("Ремонт", "Укладка плитки", "Укладка керамической плитки на стены и пол", 7500, "from", "tiles", "Tile laying", "Плитка төсеу", "Ceramic tiles on walls and floors", "Қабырға мен еденге плитка төсеу"),
    ("Ремонт", "Поклейка обоев", "Подготовка стен и поклейка обоев любого типа", 3000, "from", "wallpaper", "Wallpapering", "Тұсқағаз жапсыру", "Wall preparation and wallpapering of any type", "Қабырғаны дайындап, кез келген тұсқағазды жапсыру"),
    ("Уборка", "Генеральная уборка", "Комплексная уборка квартиры или дома", 15000, "from", "cleaning", "Deep cleaning", "Жалпы жинау", "Complete cleaning of a flat or house", "Пәтерді немесе үйді жан-жақты жинау"),
    ("Уборка", "Мытьё окон", "Мытьё окон, витражей и балконов", 5000, "from", "window", "Window cleaning", "Терезе жуу", "Windows, glass panels and balconies", "Терезе, витраж және балкондарды жуу"),
    ("Уборка", "Химчистка мебели", "Глубокая очистка диванов, кресел и матрасов", 12000, "from", "vacuum", "Furniture dry cleaning", "Жиһазды химиялық тазалау", "Deep cleaning of sofas, chairs and mattresses", "Диван, кресло және матрасты терең тазалау"),
    ("Климат", "Установка кондиционера", "Монтаж и подключение кондиционера", 25000, "from", "aircon", "Air conditioner installation", "Кондиционерді орнату", "Mounting and connecting an air conditioner", "Кондиционерді орнату және қосу"),
    ("Климат", "Обслуживание кондиционера", "Чистка, диагностика и профилактика", 8000, "from", "aircon-service", "Air conditioner service", "Кондиционерге қызмет көрсету", "Cleaning, diagnostics and maintenance", "Тазалау, диагностика және профилактика"),
    ("Климат", "Демонтаж кондиционера", "Аккуратный демонтаж с сохранением оборудования", 7000, "from", "aircon-outdoor", "Air conditioner removal", "Кондиционерді бөлшектеу", "Careful removal that keeps the equipment intact", "Жабдықты сақтай отырып мұқият бөлшектеу"),
    ("Сборка мебели", "Сборка шкафа", "Сборка и установка распашных и купе шкафов", 15000, "from", "wardrobe", "Wardrobe assembly", "Шкафты жинау", "Assembly and fitting of wardrobes", "Ашылмалы және купе шкафтарын жинау"),
    ("Сборка мебели", "Сборка кровати", "Сборка кроватей с подъёмным механизмом и без", 12000, "from", "bed", "Bed assembly", "Төсекті жинау", "Beds with and without a lifting mechanism", "Көтергіш механизмі бар және жоқ төсектерді жинау"),
    ("Сборка мебели", "Монтаж полок", "Сборка и установка настенных полок и стеллажей", 5000, "from", "shelf", "Shelf mounting", "Сөрелерді орнату", "Wall shelves and racks", "Қабырға сөрелері мен стеллаждарды орнату"),
]


def services():
    """Several concrete services per main category with photos. Needs the demo partner (run seed first) and the granted DEV Control fixture account."""
    u = find_partner(); expect(u, "no demo partner: run seed first")
    p = partner_login(u)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s}")
    done = []
    c = dev_curated.control_token(kc)
    s, categories = call("GET", "/api/v1/control/categories", c); expect(s == 200, f"categories {s}")
    for prefix, title, summary, price, ptype, asset, ten, tkk, sen, skk in SERVICES:
        cat = [x["id"] for x in categories if (x.get("titleRu") or "").startswith(prefix)]
        expect(len(cat) == 1, f"category {prefix!r}: expected exactly one, found {len(cat)}")
        have = [x for x in mine if x.get("title") == title and x.get("active", True)]
        if have: oid = have[0]["id"]
        else:
            s, svc = call("POST", "/api/v1/partner/services", p, {"city": "almaty", "title": title, "summary": summary, "priceFrom": price, "masterName": "DEV demo",
                          "included": [], "categoryId": cat[0], "workStart": "09:00", "workEnd": "18:00", "slotMinutes": 60})
            expect(s == 201, f"offer {title} {s} {svc}"); oid = svc["id"]
        s, r = call("PUT", f"/api/v1/partner/services/{oid}/content", p, {"titleKk": tkk, "titleEn": ten, "summaryKk": skk, "summaryEn": sen,
                    "priceType": ptype, "warrantyMonths": None, "works": []}); expect(s == 204, f"content {title} {s} {r}")
        photo = Path(HERE) / "seed" / f"svc-{asset}.jpg"
        expect(photo.exists(), f"missing photo asset {photo.name}")
        _upload(p, "/api/v1/partner/services", oid, photo.read_bytes())
        done.append({"title": title, "id": oid})
    consumer = kc.create_user("hs-catalog-client", roles=("consumer",))
    try:
        client = kc.tokens("zangar-client", consumer)["access_token"]
        s, cats = call("GET", "/api/v1/me/catalog/categories?city=almaty&size=100", client); expect(s == 200, f"categories {s}")
        counts = {}
        for cat in cats["items"]:
            s, page = call("GET", f"/api/v1/me/catalog/services?city=almaty&categoryId={cat['id']}&size=100", client); expect(s == 200, f"services {s}")
            for it in page["items"]:
                if it["imageUrl"]:
                    with urllib.request.urlopen(it["imageUrl"], timeout=30) as response:
                        expect(response.read(2) == b"\xff\xd8", f"{it['title']}: photo is not a JPEG")
            counts[cat["title"]] = {"total": page["total"], "with_photo": len([i for i in page["items"] if i["imageUrl"]])}
        s, found = call("GET", "/api/v1/me/catalog/services?city=almaty&query=" + urllib.parse.quote("кондиционер"), client)
        expect(s == 200 and found["total"] >= 3, "search smoke failed")
        print("DEMO_RESULT", json.dumps({"services": len(done), "per_category": counts, "search_kondicioner": found["total"]}, ensure_ascii=False))
    finally:
        kc.delete_user(consumer)


def faucet_reset():
    u = find_partner(); expect(u, "no demo partner")
    p = partner_login(u)
    s, mine = call("GET", "/api/v1/partner/services", p); expect(s == 200, f"own offers {s}")
    out = []
    for x in mine:
        if x.get("title") == DETAILS_TITLE and x.get("active", True):
            st, _b = call("POST", f"/api/v1/partner/services/{x['id']}/deactivate", p)
            expect(st == 200, f"deactivate {x['id']} failed: {st} (deactivations already done stay; run the mode again)")
            out.append({"id": x["id"], "status": st})
    print("DEMO_RESULT", json.dumps({"deactivated": out}))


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


def curated():
    dev_curated.run(sys.modules[__name__])


def switch_promo(enabled):
    control = dev_curated.control_token(kc)
    dev_marketing._set_flag(call, control, dev_marketing.PROMO_FLAG, enabled)
    print("DEMO_RESULT", json.dumps({dev_marketing.PROMO_FLAG: dev_marketing._flag(call, control, dev_marketing.PROMO_FLAG)}))


if __name__ == "__main__":
    ds._install_header_and_tolerant_admin()
    wait_ready()
    {"seed": seed, "home": home, "catalog": catalog, "details": details, "services": services, "faucet_reset": faucet_reset, "confirm": confirm, "curated": curated, "retire": retire,
     "promo_on": lambda: switch_promo(True), "promo_off": lambda: switch_promo(False)}[os.environ["DEMO_MODE"]]()
