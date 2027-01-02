"""DEV smoke checks for the company side of an order: time off, company estimates, disputes on a started order and the direct payment record."""
import datetime as dt
import secrets
import uuid


def time_off(call, expect, partner, client, specialist_id, service_id, day):
    """A specialist's day off closes that day's slots; removing it opens them again."""
    slots_path = f"/api/v1/services/{service_id}/slots?date={day}"
    s, before = call("GET", slots_path, client)
    expect(s == 200 and before and all(x["available"] for x in before), f"slots before time off {s} {before}")
    path = f"/api/v1/partner/specialists/{specialist_id}/time-off"
    s, off = call("POST", path, partner, {"startsOn": str(day), "endsOn": str(day)})
    expect(s == 201, f"add time off {s} {off}")
    s, during = call("GET", slots_path, client)
    expect(s == 200 and not any(x["available"] for x in during), f"slots during time off must be closed {s} {during}")
    s, err = call("POST", "/api/v1/booking-requests", client, {"serviceId": service_id, "slot": before[0]["start"], "street": "Abay Ave 1", "apartment": "12"},
                  "dev-" + secrets.token_hex(8))
    expect(s == 409, f"a booking on a day off must be refused {s} {err}")
    yesterday = day - dt.timedelta(days=30)
    s, err = call("POST", path, partner, {"startsOn": str(yesterday), "endsOn": str(yesterday)})
    expect(s == 422 and err["code"] == "invalid_time_off", f"a past period {s} {err}")
    s, _ = call("DELETE", f"{path}/{off['id']}", partner)
    expect(s == 204, f"remove time off {s}")
    s, after = call("GET", slots_path, client)
    expect(s == 200 and all(x["available"] for x in after), f"slots after time off {s} {after}")


def _order_in_progress(call, expect, tokens, specialist_id, service_id, slot):
    s, order = call("POST", "/api/v1/booking-requests", tokens["client"], {"serviceId": service_id, "slot": slot, "street": "Abay Ave 1", "apartment": "12"},
                    "dev-" + secrets.token_hex(8))
    expect(s == 201, f"create {s} {order}")
    s, r = call("POST", f"/api/v1/partner/booking-requests/{order['id']}/confirm", tokens["business"])
    expect(s == 200, f"confirm {s} {r}")
    s, r = call("POST", f"/api/v1/partner/booking-requests/{order['id']}/assign", tokens["business"], {"specialistId": specialist_id})
    expect(s == 200, f"assign {s} {r}")
    for action in ("accept", "depart", "arrive", "start"):
        s, r = call("POST", f"/api/v1/pro/jobs/{order['id']}/{action}", tokens["pro"])
        expect(s == 200, f"pro {action} {s} {r}")
    return order["id"]


def _company_estimate(call, expect, tokens, order, amount, answer):
    path = f"/api/v1/partner/booking-requests/{order}/estimates"
    s, est = call("POST", path, tokens["business"], {"kind": "estimate", "title": "Smoke company amount", "amountTenge": amount - 1000})
    expect(s in (200, 201), f"company estimate {s} {est}")
    s, revised = call("PUT", f"{path}/{est['id']}", tokens["business"], {"title": "Smoke company amount", "amountTenge": amount})
    expect(s == 200 and revised["amountTenge"] == amount, f"revise company estimate {s} {revised}")
    s, seen = call("GET", f"/api/v1/booking-requests/{order}/estimates", tokens["client"])
    mine = [x for x in seen if x["id"] == est["id"]] if s == 200 else []
    expect(mine and mine[0]["amountTenge"] == amount, f"the client must see the revised estimate {s} {seen}")
    expect([x["amountTenge"] for x in mine[0]["previousRevisions"]] == [amount - 1000], f"the earlier version must be kept {mine[0]}")
    decide = f"/api/v1/booking-requests/{order}/estimates/{est['id']}/{answer}"
    s, err = call("POST", decide, tokens["client"])
    expect(s == 409 and err["code"] == "estimate_revised", f"a decision on a version the client has not seen {s} {err}")
    s, r = call("POST", f"{decide}?revision={revised['revision']}", tokens["client"])
    expect(s == 200, f"{answer} company estimate {s} {r}")


def _repeated_problem_report(call, expect, tokens, order):
    """A report sent again after a lost answer is the same request, not a second one."""
    sent = []
    for _ in range(2):
        s, r = call("POST", f"/api/v1/pro/jobs/{order}/problem", tokens["pro"], {"reason": "materials", "comment": "DEV smoke problem"})
        expect(s == 201, f"pro problem report {s} {r}")
        sent.append(r["id"])
    expect(sent[0] == sent[1], f"a repeated report must return the first request {sent}")


def unfinished_dispute(call, expect, tokens, specialist_id, service_id, slot, action, amount):
    """The client rejects the company's amount and disputes the started order; only the operator's decision ends it.

    {@code action} is "complete" (with {@code amount}) or "cancel" (amount None); with no action the dispute is left open for a
    check in Control, and the order and dispute ids are returned.
    """
    order = _order_in_progress(call, expect, tokens, specialist_id, service_id, slot)
    _repeated_problem_report(call, expect, tokens, order)
    _company_estimate(call, expect, tokens, order, 25000, "reject")
    s, err = call("POST", f"/api/v1/pro/jobs/{order}/complete", tokens["pro"])
    expect(s == 409 and err["code"] == "estimate_required", f"complete with a rejected amount {s} {err}")
    s, dispute = call("POST", f"/api/v1/booking-requests/{order}/disputes", tokens["client"],
                      {"reason": "price", "description": "DEV smoke: the amount is not agreed"})
    expect(s in (200, 201), f"dispute on a started order {s} {dispute}")
    if action is None:
        return {"order": order, "dispute": dispute["id"]}
    control = tokens["control"]
    s, err = call("POST", f"/api/v1/control/disputes/{dispute['id']}/resolve", control, {"outcome": "resolved", "resolution": "DEV smoke"})
    expect(s == 422 and err["code"] == "order_action_required", f"upholding without an order action {s} {err}")
    path = f"/api/v1/control/dispute-cases/{dispute['id']}/decision"
    body = {"outcome": "resolved", "resolution": "DEV smoke decision", "orderAction": action}
    if amount is not None:
        body["amountTenge"] = amount
    key = str(uuid.uuid4())
    s, done = call("POST", path, control, body, key)
    expect(s == 200, f"operator {action} {s} {done}")
    s, again = call("POST", path, control, body, key)
    expect(s == 200 and again["replayed"] is True, f"replay of the decision {s} {again}")
    s, seen = call("GET", f"/api/v1/booking-requests/{order}", tokens["client"])
    status = "completed" if action == "complete" else "cancelled"
    expect(s == 200 and seen["status"] == status, f"the client must see the order {status} {s} {seen}")
    return order


def company_dispute_lifecycle(call, expect, tokens, specialist_id, service_id, slot, amount):
    """The client approves the company's amount, the company's own dispute is dismissed and the order runs to its payment record.

    Returns the order id and how the payment ended: {@code "received"}, or why no payment could be recorded.
    """
    order = _order_in_progress(call, expect, tokens, specialist_id, service_id, slot)
    _company_estimate(call, expect, tokens, order, amount, "approve")
    client, business = tokens["client"], tokens["business"]
    path = f"/api/v1/partner/booking-requests/{order}/disputes"
    body = {"reason": "other", "description": "DEV smoke: opened by the company"}
    s, dispute = call("POST", path, business, body)
    expect(s == 201, f"company dispute on a started order {s} {dispute}")
    s, err = call("POST", path, business, body)
    expect(s == 409 and err["code"] == "dispute_open", f"a second open dispute {s} {err}")
    s, seen = call("GET", f"/api/v1/booking-requests/{order}/disputes", client)
    expect(s == 200 and any(x["id"] == dispute["id"] for x in seen), f"the client must see the company's dispute {s} {seen}")
    s, decided = call("POST", f"/api/v1/control/disputes/{dispute['id']}/resolve", tokens["control"],
                      {"outcome": "rejected", "resolution": "DEV smoke: the order goes on"})
    expect(s == 200 and decided["status"] == "rejected", f"dismiss the company dispute {s} {decided}")
    s, done = call("POST", f"/api/v1/pro/jobs/{order}/complete", tokens["pro"])
    expect(s == 200 and done["status"] == "completed", f"complete after the dismissed dispute {s} {done}")
    s, confirmed = call("POST", f"/api/v1/booking-requests/{order}/confirm-completion", client)
    expect(s == 200, f"confirm completion {s} {confirmed}")
    return order, _direct_payment(call, expect, client, business, order, amount)


def _direct_payment(call, expect, client, business, order, amount):
    """The company records that the client paid it directly; no money moves through ZANGAR."""
    path = f"/api/v1/partner/orders/{order}/payment"
    s, view = call("GET", path, business)
    expect(s == 200, f"company payment view {s} {view}")
    if view["mode"] != "direct" or not view["canConfirm"] or not view["methods"]:
        return f"not_recorded mode={view['mode']} can_confirm={view['canConfirm']} methods={len(view['methods'])}"
    expect(view["amountTenge"] == amount, f"the amount due is the approved estimate {view}")
    receipt = {"amountTenge": amount, "method": view["methods"][0]}
    s, paid = call("POST", f"{path}/confirm", business, receipt)
    expect(s == 200 and paid["payment"], f"record the receipt {s} {paid}")
    s, mine = call("GET", f"/api/v1/me/payments/{paid['payment']['id']}", client)
    expect(s == 200, f"the client must see the payment record {s} {mine}")
    return "received"
