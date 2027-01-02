"""Opt-in step of the Beauty DEV demo: lasting visits of the Client test login at the QA salon, one per state the apps
draw, so that Client, Business and Pro screens can be captured. Through the public APIs, no SQL.

Idempotent: a state that already has a visit is left alone, so a later run only tops up what was used or ran out.
A visit to be completed is moved by the salon to the next quarter hour (the salon has no lead time), so nothing waits.
"""
import datetime
import uuid

import beauty_demo_scenarios as scenarios

CLIENT_LOGIN = "zangar-demo-client"
LIVE = ("pending", "confirmed", "assigned", "accepted")
# The salon's usual day (beauty-dev-demo.ensure_catalog).
OPENS, CLOSES = datetime.time(9), datetime.time(21)
# Performed now, so the salon is open around the clock while these are made; the rest are booked in its usual day.
PERFORMED = ("toPay", "paymentClaimed", "paymentDisputed", "paidAndReviewed")


def tokens_of(demo):
    """Full token sets (they are refreshed) of the Client, Business and Pro fixtures, with the DEV test code."""
    import dev_device_fixtures as fixtures

    demo.expect(fixtures.render_var("ZANGAR_ENV") == "dev", "DEV Identity only")
    code = fixtures.render_var("ZANGAR_OTP_TEST_CODE")
    previous, plain = demo.kc.sms_code, demo.kc.auth_url

    def scoped(client, challenge, redirect=None, **options):
        if client == "zangar-client":  # without these scopes a booking carries no name or phone
            options["extra"] = {"scope": "openid zangar-profile zangar-phone"}
        return plain(client, challenge, redirect, **options)

    demo.kc.sms_code, demo.kc.auth_url = (lambda phone: code), scoped
    try:
        return [scenarios.Who(demo, app, demo.kc.tokens(app, {"username": name, "phone": phone}))
                for app, name, phone in (("zangar-client", CLIENT_LOGIN, fixtures.CLIENT_PHONE),
                                         ("zangar-business", "zangar-demo-business", fixtures.BUSINESS_PHONE),
                                         ("zangar-pro", "zangar-demo-pro", fixtures.PRO_PHONE))]
    finally:
        demo.kc.sms_code, demo.kc.auth_url = previous, plain


def state_of(visit):
    """Which drawn state a visit of the Client test login stands for, or None."""
    status, payment = visit["status"], visit.get("paymentStatus")
    if status in ("pending", "cancelled"):
        return status
    if status in ("confirmed", "assigned", "accepted"):
        return "awaitingPriceConsent" if visit.get("finalPriceStatus") == "proposed" else "confirmed"
    if status == "completed":
        if payment == "succeeded":
            return "paidAndReviewed" if visit.get("reviewed") else None
        return {"processing": "paymentClaimed", "disputed": "paymentDisputed"}.get(payment, "toPay")
    return None


def next_quarter(demo):
    now = datetime.datetime.now(demo.ZONE).replace(second=0, microsecond=0)
    return now + datetime.timedelta(minutes=15 - now.minute % 15)


def completed(demo, walk, service, specialist):
    visit = walk.assigned(service, specialist)["id"]
    start = next_quarter(demo)
    for ahead in range(4):  # the next quarter may be taken by an earlier run's visit
        slot = (start + datetime.timedelta(minutes=30 * ahead)).isoformat()
        status, answer = demo.call("POST", f"/api/v1/partner/appointments/{visit}/reschedule", walk.owner(),
                                   {"slotStart": slot, "specialistId": specialist})
        if status == 200:
            walk.perform(visit)
            return visit
        demo.expect(status in (409, 422), f"reschedule -> {status} {(answer or {}).get('code')}")
    demo.expect(False, "no free time to perform the visit now")


def create(demo, walk, state, fixed, from_service, specialist):
    # From tomorrow on, so that the visit is still ahead when the screens are captured.
    if state == "pending":
        walk.book(fixed, specialist, first_day=2)
    elif state == "confirmed":
        visit = walk.book(fixed, specialist)["id"]
        walk.partner("POST", visit, "/confirm", {"specialistId": specialist})
        current = scenarios.instant(walk.consumer("GET", visit)["slotStart"])
        later = next(s for s in walk.slots(fixed, 3) if scenarios.instant(s) > current)
        walk.consumer("POST", visit, "/reschedule", {"slotStart": later})  # the moved visit the client asked for
        if walk.consumer("GET", visit)["status"] == "pending":
            walk.partner("POST", visit, "/confirm", {"specialistId": specialist})
    elif state == "cancelled":
        visit = walk.book(fixed, specialist, first_day=3)["id"]
        walk.consumer("POST", visit, "/cancel", {"reason": "DEV demo"})
    elif state == "awaitingPriceConsent":
        visit = walk.book(from_service, specialist)["id"]
        walk.partner("POST", visit, "/confirm", {"specialistId": specialist})
        walk.partner("POST", visit, "/final-price", {"amountTenge": demo.SERVICES[1]["priceFromTenge"] + 3000})
    else:
        visit = completed(demo, walk, fixed, specialist)
        if state == "toPay":
            return
        method = walk.consumer("PUT", visit, "/payment", {"method": "cash"})
        walk.consumer("POST", visit, "/payment/claim")
        if state == "paymentDisputed":
            walk.partner("POST", visit, "/payment/reject", {"reason": "DEV demo"})
        elif state == "paidAndReviewed":
            walk.partner("POST", visit, "/payment/confirm", {"amountTenge": method["amountTenge"], "method": "cash"})
            walk.consumer("POST", visit, "/review", {"rating": 5, "comment": "[DEV demo]"}, statuses=(200, 201))


STATES = PERFORMED + ("cancelled", "pending", "confirmed", "awaitingPriceConsent")


def outside_hours(demo, visit):
    """A visit still ahead that the usual day cannot hold: it would stop the salon's hours from being put back."""
    if visit["status"] not in LIVE:
        return False
    start, end = (scenarios.instant(visit[k]).astimezone(demo.ZONE) for k in ("slotStart", "slotEnd"))
    now = datetime.datetime.now(datetime.timezone.utc)
    return end > now and (start.time() < OPENS or end.time() > CLOSES or start.date() != end.date())


def run(demo):
    # One sign-in per fixture: a second one-time code right after the first is not accepted.
    client, business, pro = tokens_of(demo)

    def visits():
        return demo.ok("GET", "/api/v1/consumer/appointments?size=200", client())

    for visit in visits():  # left by a run that stopped half way
        if outside_hours(demo, visit):
            demo.ok("POST", f"/api/v1/consumer/appointments/{visit['id']}/cancel", client(), {"reason": "DEV demo"})
    fixtures = demo.ensure_qa_fixtures(business(), pro())
    salon, specialist = fixtures["salon"], fixtures["specialist"]
    fixed, from_service = demo.ensure_catalog(business())[:2]
    walk = scenarios.Walk(demo, salon, client, business, [specialist])

    def present():
        now = datetime.datetime.now(datetime.timezone.utc)
        return {state_of(v) for v in visits() if v["partnerId"] == salon
                and (v["status"] in ("completed", "cancelled") or scenarios.instant(v["slotStart"]) > now)}

    results = {}

    def make(state):
        try:
            create(demo, walk, state, fixed, from_service, specialist)
            results[state] = "created"
        except (SystemExit, StopIteration, KeyError) as error:
            results[state] = f"FAILED {type(error).__name__}: {error}"

    have = present()
    results.update({state: "kept" for state in STATES if state in have})
    todo = [state for state in STATES if state not in have]
    if any(state in PERFORMED for state in todo):
        scenarios.hours(demo, business(), "00:00", "23:59")
        try:
            for state in [s for s in todo if s in PERFORMED]:
                make(state)
        finally:
            for visit in visits():  # one that could not be performed
                if outside_hours(demo, visit):
                    demo.call("POST", f"/api/v1/consumer/appointments/{visit['id']}/cancel", client(), {"reason": "DEV demo"})
            demo.ensure_catalog(business())
    for state in [s for s in todo if s not in PERFORMED]:
        make(state)
    demo.ok("PUT", f"/api/v1/consumer/favorites/salons/{salon}", client(), statuses=(200, 201, 204))
    missing = [s for s in STATES if s not in present()]
    return {"salon": salon, "states": results, "missing": missing,
            "proSees": len(demo.ok("GET", "/api/v1/pro/appointments?size=200", pro()))}
