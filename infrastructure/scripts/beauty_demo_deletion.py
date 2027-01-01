"""Opt-in step of the Beauty DEV demo: one synthetic client deletes the account and Beauty erases its part (ADR-025).

The client books a visit and asks Home Services for the deletion. While the visit is live Beauty must hold it; after the
cancel the platform erases the account, Beauty purges and the sign-in is disabled. Home Services DEV must be carrying out
deletions with no grace period while this runs; with a grace period the request is withdrawn and the check fails.
Prints the account id of the synthetic client and ids only."""
import json
import os
import time
import urllib.error
import urllib.request
import uuid
from datetime import datetime, timedelta, timezone

import beauty_demo_scenarios as scenarios

BLOCKED_SECONDS = 180
ERASE_SECONDS = 600


def home(demo, method, token, body=None):
    request = urllib.request.Request(os.environ["HS_URL"].rstrip("/") + "/api/v1/me/account-deletion", method=method,
                                     data=None if body is None else json.dumps(body).encode(),
                                     headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=240) as response:
            return json.loads(response.read())
    except urllib.error.HTTPError as error:
        demo.expect(False, f"{method} account-deletion -> {error.code}")


def account(demo, subject):
    status, user = demo.kc.adm("GET", f"/users/{subject}")
    demo.expect(status == 200, f"user read {status}")
    return user


def run(demo, session, salon, service):
    owner = scenarios.Who(demo, "zangar-business", session)
    owner.at = 0  # signed in some calls ago
    phone, tokens = demo.client_signin()
    client = scenarios.Who(demo, "zangar-client", tokens)
    subject = demo.kc.verify(client())["sub"]
    visit = None
    try:
        demo.ok("PUT", f"/api/v1/consumer/favorites/salons/{salon}", client(), statuses=(200, 201, 204))
        visit = demo.ok("POST", "/api/v1/consumer/appointments", client(),
                        {"serviceId": service, "slotStart": demo.free_slot(salon, service)}, str(uuid.uuid4()),
                        statuses=(201,))["id"]
        view = home(demo, "POST", client(), {"confirm": True})
        due = scenarios.instant(view["scheduledFor"])
        demo.expect(due <= datetime.now(timezone.utc) + timedelta(minutes=2),
                    "Home Services still has a grace period: nothing is checked")
        print("DEMO_DELETION_REQUESTED", json.dumps({"subject": subject, "appointment": visit}), flush=True)
        time.sleep(BLOCKED_SECONDS)  # a live visit must hold the erasure
        demo.expect(account(demo, subject)["enabled"], "the account was erased while a visit was live")
        demo.ok("POST", f"/api/v1/consumer/appointments/{visit}/cancel", client(), {"reason": "DEV check"})
        cancelled = datetime.now(timezone.utc)
        deadline = time.time() + ERASE_SECONDS
        while account(demo, subject)["enabled"]:
            demo.expect(time.time() < deadline, "the account was not erased in time")
            time.sleep(10)
        while True:
            seen = demo.ok("GET", f"/api/v1/partner/appointments/{visit}", owner())
            left = [key for key in ("clientName", "clientPhoneMasked") if seen.get(key)]
            if not left:
                break
            demo.expect(time.time() < deadline, "the salon still sees " + ", ".join(left))
            time.sleep(10)
        return {"subject": subject, "appointment": visit, "heldWhileVisitLive": True, "signInDisabled": True,
                "salonSeesNoContact": True,
                "secondsAfterCancel": int((datetime.now(timezone.utc) - cancelled).total_seconds())}
    finally:
        cleanup(demo, client, subject, visit, phone)


def cleanup(demo, client, subject, visit, phone):
    """A check that failed midway must leave neither a pending request nor a live visit."""
    if account(demo, subject)["enabled"]:
        try:
            home(demo, "DELETE", client())
            if visit:
                demo.call("POST", f"/api/v1/consumer/appointments/{visit}/cancel", client(), {"reason": "DEV check"})
        except (SystemExit, OSError) as error:
            print("DEMO_DELETION_CLEANUP", error)
    demo.delete_client(phone)
