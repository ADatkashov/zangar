"""Opt-in step of the Beauty DEV demo: the rest of a visit's life through the public APIs, as the apps call them.

Taken slot, reschedule by the client and by the salon, salon decline and cancel, no-show, completion without any client
confirmation, direct payment (claim, reject, confirm, 0% commission), review, favourite salon and the "from" price
(accepted, declined and unanswered proposals). The salon's hours are widened to the whole day while it runs and put back.
Visits that can still be cancelled are cancelled and the temporary client is deleted; completed visits stay on DEV."""
import datetime
import json
import time
import uuid

# A visit may be started this long before its booked time (zangar.booking.start-early-window).
EARLY = datetime.timedelta(minutes=30)
# Identity issues five-minute access tokens.
REFRESH_AFTER = 200


class Who:
    def __init__(self, demo, client_id, tokens):
        self.demo, self.client_id, self.tokens, self.at = demo, client_id, tokens, time.time()

    def __call__(self):
        if time.time() - self.at > REFRESH_AFTER:
            status, body, _ = self.demo.kc.refresh(self.client_id, self.tokens["refresh_token"])
            self.demo.expect(status == 200, f"token refresh {status}")
            self.tokens, self.at = json.loads(body), time.time()
        return self.tokens["access_token"]


def instant(text):
    return datetime.datetime.fromisoformat(text.replace("Z", "+00:00"))


class Walk:
    def __init__(self, demo, salon, client, owner, specialists):
        self.demo, self.salon, self.client, self.owner, self.specialists = demo, salon, client, owner, specialists
        self.booked = []

    def slots(self, service, first_day):
        today = datetime.datetime.now(self.demo.ZONE).date()
        for ahead in range(first_day, 8):
            day = today + datetime.timedelta(days=ahead)
            listed = self.demo.ok("GET", f"/api/v1/public/salons/{self.salon}/slots?serviceIds={service}&date={day}")
            yield from (s["start"] for s in listed if s["available"])

    def book(self, service, specialist, first_day=1):
        """The first listed slot this specialist is free at: the salon list counts any specialist."""
        for slot in self.slots(service, first_day):
            body = {"serviceId": service, "specialistId": specialist, "slotStart": slot}
            status, answer = self.demo.call("POST", "/api/v1/consumer/appointments", self.client(), body, str(uuid.uuid4()))
            if status == 201:
                self.booked.append(answer["id"])
                return answer
            self.demo.expect(status == 409, f"book -> {status} {(answer or {}).get('code')}")
        raise SystemExit("DEMO_FAILED no free slot for the specialist")

    def consumer(self, method, visit, action="", body=None, statuses=(200,)):
        path = f"/api/v1/consumer/appointments/{visit}{action}"
        return self.demo.ok(method, path, self.client(), body, statuses=statuses)

    def partner(self, method, visit, action="", body=None, statuses=(200,)):
        path = f"/api/v1/partner/appointments/{visit}{action}"
        return self.demo.ok(method, path, self.owner(), body, statuses=statuses)

    def is_(self, visit, status):
        got = self.consumer("GET", visit)["status"]
        self.demo.expect(got == status, f"the client sees {got}, not {status}")

    def refused(self, token, method, path, body, code, key=None):
        status, answer = self.demo.call(method, path, token, body, key)
        got = (status, (answer or {}).get("code"))
        self.demo.expect(got == (409, code), f"expected 409 {code}, got {got}")

    def taken_slot(self, fixed):
        first = self.book(fixed, self.specialists[0])
        body = {"serviceId": fixed, "specialistId": self.specialists[0], "slotStart": first["slotStart"]}
        self.refused(self.client(), "POST", "/api/v1/consumer/appointments", body, "slot_taken", str(uuid.uuid4()))
        self.consumer("POST", first["id"], "/cancel", {"reason": "DEV check"})

    def reschedule_and_salon_cancel(self, fixed):
        visit = self.book(fixed, self.specialists[0])["id"]
        for by_salon in (False, True):
            current = instant(self.consumer("GET", visit)["slotStart"])
            new = next(s for s in self.slots(fixed, 2) if instant(s) >= current + datetime.timedelta(hours=2))
            if by_salon:
                self.partner("POST", visit, "/confirm", {"specialistId": self.specialists[0]})
                self.partner("POST", visit, "/reschedule", {"slotStart": new, "specialistId": self.specialists[0]})
            else:
                self.consumer("POST", visit, "/reschedule", {"slotStart": new})
            seen = self.consumer("GET", visit)["slotStart"]
            self.demo.expect(instant(seen) == instant(new), "the client does not see the new time")
        self.partner("POST", visit, "/cancel")
        self.is_(visit, "cancelled")

    def decline(self, fixed):
        visit = self.book(fixed, self.specialists[0])["id"]
        self.partner("POST", visit, "/decline")
        self.is_(visit, "declined")

    def no_show(self, fixed):
        now = datetime.datetime.now(self.demo.ZONE).replace(second=0, microsecond=0)
        start = now - datetime.timedelta(minutes=now.minute % 15)
        body = {"serviceIds": [fixed], "slotStart": start.isoformat(), "clientName": "[DEV demo] Walk-in"}
        visit = self.demo.ok("POST", "/api/v1/partner/appointments", self.owner(), body, str(uuid.uuid4()),
                             statuses=(201,))["id"]
        seen = self.partner("POST", visit, "/no-show")["status"]
        self.demo.expect(seen == "no_show", f"no-show gave {seen}")

    def assigned(self, service, specialist):
        visit = self.book(service, specialist, first_day=0)
        self.partner("POST", visit["id"], "/confirm", {"specialistId": specialist})
        return visit

    def perform(self, visit):
        self.partner("POST", visit, "/start")
        self.partner("POST", visit, "/complete")
        self.is_(visit, "completed")

    def payment_and_review(self, visit):
        self.perform(visit)
        method = self.consumer("PUT", visit, "/payment", {"method": "cash"})
        amount = method["amountTenge"]
        self.demo.expect(method["commissionTenge"] == 0, "Direct Payment Mode takes no commission")
        self.demo.expect(self.consumer("POST", visit, "/payment/claim")["status"] == "processing", "claim")
        rejected = self.partner("POST", visit, "/payment/reject", {"reason": "DEV check"})
        self.demo.expect(rejected["status"] == "disputed", "reject")
        self.consumer("POST", visit, "/payment/claim")
        paid = self.partner("POST", visit, "/payment/confirm", {"amountTenge": amount, "method": "cash"})
        self.demo.expect(paid["status"] == "succeeded", "confirm")
        self.consumer("POST", visit, "/review", {"rating": 5, "comment": "[DEV demo]"}, statuses=(200, 201))
        self.refused(self.client(), "POST", f"/api/v1/consumer/appointments/{visit}/review", {"rating": 4},
                     "review_exists")
        self.demo.expect(self.partner("GET", visit, "/review")["rating"] == 5, "the salon does not see the review")

    def from_price(self, visit, base):
        agreed, more, unanswered = base + 3000, base + 6000, base + 8000
        for amount, answer in ((agreed, "accept"), (more, "decline")):
            self.partner("POST", visit, "/final-price", {"amountTenge": amount})
            self.consumer("POST", visit, f"/final-price/{answer}", {"amountTenge": amount})
        due = self.consumer("GET", visit, "/payment")["amountTenge"]
        self.demo.expect(due == agreed, f"after a declined increase {due} is due, not the agreed {agreed}")
        self.partner("POST", visit, "/final-price", {"amountTenge": unanswered})
        self.perform(visit)
        due = self.consumer("GET", visit, "/payment")["amountTenge"]
        self.demo.expect(due == agreed, f"an unanswered increase changed the amount due to {due}")

    def favourite(self):
        path = f"/api/v1/consumer/favorites/salons/{self.salon}"
        self.demo.ok("PUT", path, self.client(), statuses=(200, 201, 204))
        listed = self.demo.ok("GET", "/api/v1/consumer/favorites/salons", self.client())
        self.demo.expect(self.salon in json.dumps(listed), "the favourite salon is not listed")
        self.demo.ok("DELETE", path, self.client(), statuses=(200, 204))

    def leave_nothing_open(self):
        for visit in self.booked:
            self.demo.call("POST", f"/api/v1/consumer/appointments/{visit}/cancel", self.client(), {"reason": "DEV check"})


def hours(demo, owner, start, end):
    days = [{"weekday": day, "startTime": start, "endTime": end} for day in range(1, 8)]
    demo.ok("PUT", "/api/v1/partner/schedule", owner, {"days": days}, statuses=(204,))


def run(demo, session, salon, services):
    fixed, from_service = services[0], services[1]
    # The owner's sign-in of this run: a second one-time code right after the first is refused.
    owner = Who(demo, "zangar-business", session)
    owner.at = 0  # refreshed on first use
    phone, tokens = demo.client_signin()
    client = Who(demo, "zangar-client", tokens)
    results, walk = {}, None

    def check(name, step):
        try:
            value = step()
        except (SystemExit, StopIteration, KeyError) as error:
            results[name] = f"FAILED {type(error).__name__}: {error}"
            return None
        results[name] = "ok"
        return value

    try:
        specialists = [s["id"] for s in demo.ok("GET", "/api/v1/partner/specialists", owner())
                       if s["name"] in demo.SPECIALISTS]
        demo.expect(len(specialists) == 2, "the demo salon needs its two specialists")
        walk = Walk(demo, salon, client, owner, specialists)
        hours(demo, owner(), "00:00", "23:59")
        check("favourite", walk.favourite)
        check("takenSlot", lambda: walk.taken_slot(fixed))
        check("rescheduleAndSalonCancel", lambda: walk.reschedule_and_salon_cancel(fixed))
        check("salonDecline", lambda: walk.decline(fixed))
        check("noShow", lambda: walk.no_show(fixed))
        paid = check("bookToday", lambda: walk.assigned(fixed, specialists[0]))
        priced = check("bookTodayFrom", lambda: walk.assigned(from_service, specialists[1]))
        now = datetime.datetime.now(datetime.timezone.utc)
        waits = {}
        for name, visit in (("completionPaymentReview", paid), ("fromPrice", priced)):
            if visit:
                waits[name] = (instant(visit["slotStart"]) - EARLY - now).total_seconds() + 10
        for name, wait in waits.items():
            if wait > 20 * 60:
                results[name] = "FAILED the slot is too far ahead to perform: run earlier in the Almaty day"
        time.sleep(max([0] + [wait for wait in waits.values() if wait <= 20 * 60]))
        paid = None if "completionPaymentReview" in results else paid
        priced = None if "fromPrice" in results else priced
        if paid:
            check("completionPaymentReview", lambda: walk.payment_and_review(paid["id"]))
        if priced:
            check("fromPrice", lambda: walk.from_price(priced["id"], demo.SERVICES[1]["priceFromTenge"]))
    finally:
        if walk:
            walk.leave_nothing_open()
        demo.ensure_catalog(owner())
        demo.delete_client(phone)
    return results
