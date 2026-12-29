"""Offline proof that the DEV curated Home blocks are made once and then updated. In-memory stand-in for the API; no network."""
import datetime, sys, types, unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import dev_curated as curated  # noqa: E402

TITLES = (*curated.SEASONAL, curated.OFFER_SERVICE)


class FakeDemo:
    SERVICES = [("cat", curated.OFFER_SERVICE, "s", 25000, "from", "a", "en", "kk", "sen", "skk")]

    def __init__(self, titles=TITLES):
        self.mine = [{"id": f"id{n}", "title": t, "active": True} for n, t in enumerate(titles)]
        self.store = {"collections": [], "offers": []}
        self.writes, self.price_type = [], "from"

    def expect(self, condition, message):
        assert condition, message

    def call(self, method, path, _token, data=None):
        if path == "/api/v1/partner/services":
            return 200, self.mine
        if path.endswith("/content"):
            self.price_type = data["priceType"]
            return 204, ""
        kind = path.split("/")[5]
        if method == "GET":
            return 200, list(self.store[kind])
        self.writes.append((method, kind))
        extra = {"city": "almaty", "basePrice": 25000, "discountedPrice": 22500, "live": True}
        if method == "POST":
            self.store[kind].append({"id": kind[0] + "1", **extra, **data})
        return (201 if method == "POST" else 200), {"id": kind[0] + "1", **extra, **data}


NOW = datetime.datetime(2027, 1, 1, tzinfo=datetime.timezone.utc)


class CuratedTest(unittest.TestCase):
    def test_the_first_run_creates_and_the_second_updates(self):
        demo = FakeDemo()
        first = curated.apply(demo, "c", "p", NOW)
        self.assertEqual([("POST", "collections"), ("POST", "offers")], demo.writes)
        self.assertEqual("fixed", demo.price_type)
        self.assertEqual([25000, 22500], first["price"])
        demo.writes.clear()
        curated.apply(demo, "c", "p", NOW)
        self.assertEqual([("PUT", "collections"), ("PUT", "offers")], demo.writes)

    def test_missing_demo_services_stop_it_before_any_write(self):
        demo = FakeDemo(titles=curated.SEASONAL)
        with self.assertRaises(AssertionError):
            curated.apply(demo, "c", "p", NOW)
        self.assertEqual([], demo.writes)

    def test_signs_in_as_the_dev_control_account_and_only_on_dev(self):
        asked = []
        kc = types.SimpleNamespace(REALM="zangar-dev", tokens=lambda client, user: asked.append((client, user)) or {"access_token": "t"})
        demo = FakeDemo()
        demo.kc = kc
        kc.sms_code = previous = lambda _phone: "other"
        fixtures = types.SimpleNamespace(OPERATOR="operator", CONTROL_PHONE="+2", account_by_name=lambda _n: {"id": "1"},
                                         render_var=lambda name: "+1,+2" if name.endswith("NUMBERS") else "000000")
        self.assertEqual("t", curated.operator_token(demo, fixtures))
        self.assertEqual([("zangar-control", {"username": "operator", "phone": "+2"})], asked)
        self.assertIs(previous, kc.sms_code)   # later sign-ins of the same run keep their SMS source
        kc.REALM = "zangar-prod"
        with self.assertRaises(AssertionError):
            curated.operator_token(demo, fixtures)


if __name__ == "__main__":
    unittest.main()
