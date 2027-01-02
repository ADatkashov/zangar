"""Offline proof that the DEV device fixtures can run again: the second run creates nothing and finishes any step that was left half done.
A tiny in-memory stand-in for the Home Services API; no network, no credentials."""
import os, sys, unittest
from pathlib import Path

os.environ.setdefault("HS_URL", "https://hs.invalid")
os.environ.setdefault("KC_URL", "https://kc.invalid")
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import dev_device_fixtures as fx  # noqa: E402


class FakeApi:
    def __init__(self):
        self.partner = None
        self.specialists, self.offers, self.orders, self.disputes = [], [], [], []
        self.estimates = []
        self.writes = []

    def call(self, method, path, token, data=None, *, statuses=(200,), key=None):
        r = self._route(method, path, data)
        assert r[0] in statuses, f"{method} {path}: HTTP {r[0]}"
        if method != "GET":
            self.writes.append((method, path))
        return r

    def _order(self, oid):
        return next(o for o in self.orders if o["id"] == oid)

    def _route(self, m, p, d):
        if (m, p) == ("POST", "/control/partners"):
            if self.partner:
                return 409, {"code": "already_linked"}
            self.partner = {"id": "partner1"}
            return 201, self.partner
        if (m, p) == ("POST", "/control/partners/partner1/specialists"):
            self.specialists.append({"id": "sp1", "name": d["name"]})
            return 201, self.specialists[-1]
        if (m, p) == ("GET", "/partner/specialists"):
            return 200, list(self.specialists)
        if (m, p) == ("GET", "/partner/services"):
            return 200, list(self.offers)
        if (m, p) == ("POST", "/partner/services"):
            self.offers.append({"id": f"off{len(self.offers)}", "title": d["title"]})
            return 201, self.offers[-1]
        if m == "PUT" and p.startswith("/partner/services/"):
            offer = next(o for o in self.offers if o["id"] == p.rsplit("/", 1)[1])
            offer["categoryId"] = d["categoryId"]
            return 200, offer
        if (m, p) == ("GET", "/booking-requests"):
            return 200, list(self.orders)
        if (m, p) == ("POST", "/booking-requests"):
            self.orders.append({"id": f"ord{len(self.orders)}", "serviceId": d["serviceId"], "status": "pending"})
            return 201, self.orders[-1]
        parts = p.strip("/").split("/")
        if m == "POST" and parts[0] == "partner" and parts[-1] in ("confirm", "assign"):
            o = self._order(parts[2])
            o["status"] = "confirmed" if parts[-1] == "confirm" else "assigned"
            return 200, {"status": o["status"]}
        if parts[0] == "booking-requests" and len(parts) > 2 and parts[2] == "estimates":
            if m == "GET":
                return 200, [e for e in self.estimates if e["bookingId"] == parts[1]]
            self.estimates[int(parts[3][3:])]["status"] = "approved"
            return 200, self.estimates[int(parts[3][3:])]
        if m == "POST" and parts[0] == "pro" and parts[-1] == "estimates":
            self.estimates.append({"id": f"est{len(self.estimates)}", "bookingId": parts[2], "kind": d["kind"], "status": "proposed"})
            return 201, self.estimates[-1]
        if m == "POST" and parts[0] == "pro":
            o = self._order(parts[2])
            o["status"] = {"accept": "accepted", "depart": "en_route", "arrive": "arrived", "start": "in_progress", "complete": "completed"}[parts[-1]]
            return 200, {"status": o["status"]}
        if parts[-1] == "disputes" and parts[0] == "booking-requests":
            if m == "GET":
                return 200, list(self.disputes)
            self.disputes.append({"bookingId": parts[1]})
            return 201, self.disputes[-1]
        raise AssertionError(f"unexpected {m} {p}")


def run(api):
    toks = {"business": "b", "pro": "p", "client": "c"}
    sp = fx.ensure_specialist(api.call, "ctl", "b", "bid", "pid")
    return sp, fx.ensure_dataset(api.call, toks, sp, lambda sid, i: "2026-12-09T09:00:00+05:00")


class Idempotent(unittest.TestCase):
    def test_second_run_changes_nothing(self):
        api = FakeApi()
        sp1, jobs1 = run(api)
        self.assertEqual([o["status"] for o in api.orders], ["pending", "assigned", "completed"])
        self.assertEqual([(e["kind"], e["status"]) for e in api.estimates], [("estimate", "approved")])
        self.assertEqual(len(api.disputes), 1)
        api.writes.clear()
        sp2, jobs2 = run(api)
        self.assertEqual((sp1, jobs1), (sp2, jobs2))
        self.assertEqual(api.writes, [("POST", "/control/partners")], "only the 409-answered partner probe may write")
        self.assertEqual((len(api.offers), len(api.orders), len(api.disputes)), (3, 3, 1))

    def test_a_service_without_a_category_gets_one_once(self):
        api = FakeApi()
        run(api)
        api.offers[0].update(categoryId=None, summary="s", priceFrom=1, master={"name": "m"}, hours={"start": "09:00", "end": "18:00"}, slotMinutes=60)
        api.writes.clear()
        run(api)
        run(api)
        self.assertEqual([w for w in api.writes if w[0] == "PUT"], [("PUT", "/partner/services/off0")])

    def test_half_done_run_is_finished(self):
        api = FakeApi()
        run(api)
        api._order("ord2")["status"] = "arrived"      # a previous run stopped here
        api.disputes.clear()
        run(api)
        self.assertEqual(api._order("ord2")["status"], "completed")
        self.assertEqual(len(api.disputes), 1)
        self.assertEqual(len(api.orders), 3)

    def test_finished_lifecycle_order_is_replaced_once(self):
        api = FakeApi()
        _, first = run(api)
        api._order("ord1")["status"] = "completed"    # the Pro lifecycle E2E finished it
        _, second = run(api)
        self.assertNotEqual(first[1], second[1])
        self.assertEqual(api._order(second[1])["status"], "assigned")
        self.assertEqual((first[0], first[2]), (second[0], second[2]))
        _, third = run(api)
        self.assertEqual(second, third)
        self.assertEqual(len(api.orders), 4)

    def test_linked_partner_without_specialist_is_reported(self):
        api = FakeApi()
        api.partner = {"id": "partner1"}
        with self.assertRaises(AssertionError):
            fx.ensure_specialist(api.call, "ctl", "b", "bid", "pid")


if __name__ == "__main__":
    unittest.main()
