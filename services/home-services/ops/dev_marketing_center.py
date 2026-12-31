"""Control marketing checks of the Home Services DEV smoke. Nothing is sent, published or spent: the paid campaign has a
zero budget and is cancelled, the AI provider is the offline mock, the partner lead is synthetic and erased."""
import datetime as dt
import secrets

API = "/api/v1/control/marketing"
FLAGS = ("marketing.campaigns", "marketing.deep_links", "marketing.ai")


def _expect(condition, message):
    if not condition:
        raise AssertionError(message)


def _ok(call, token, method, path, body=None, status=200):
    s, r = call(method, API + path, token, body)
    _expect(s == status, f"{method} {path} {s} {r}")
    return r


def _paid_campaign_is_blocked(call, step, control):
    now = dt.datetime.now(dt.timezone.utc)
    campaign = _ok(call, control, "POST", "/campaigns", {
        "name": "DEV smoke zero budget " + secrets.token_hex(3), "objective": "awareness", "channel": "google_ads",
        "cities": ["almaty"], "budgetTotalTenge": 0, "startsAt": (now - dt.timedelta(minutes=1)).isoformat(),
        "endsAt": (now + dt.timedelta(hours=1)).isoformat()}, status=201)
    path = f"/campaigns/{campaign['id']}"
    try:
        s, early = call("POST", f"{API}{path}/actions/schedule", control, {})
        _expect(s in (409, 422), f"an unapproved campaign must not be scheduled {s} {early}")
        _ok(call, control, "POST", path + "/submit")
        _ok(call, control, "POST", path + "/approve", {})
        _ok(call, control, "POST", path + "/actions/schedule", {})
        gate = _ok(call, control, "GET", path + "/spend-gate")
        codes = sorted({b["code"] for b in gate["blockers"]})
        _expect(gate["allowed"] is False and {"budget_zero", "paid_ads_disabled"} <= set(codes), f"spend gate {gate}")
        s, launched = call("POST", f"{API}{path}/actions/launch", control, {})
        _expect(s in (409, 422), f"a zero budget must block the launch {s} {launched}")
        _ok(call, control, "POST", "/providers/google_ads/dry-run", {"campaignId": campaign["id"]})
    finally:
        call("POST", f"{API}{path}/actions/cancel", control, {})
    step("marketing_spend_gate", launch_refused=True, blockers=codes)


def _content_and_lead(call, step, control):
    item = _ok(call, control, "POST", "/content", {
        "type": "social_post", "name": "DEV smoke " + secrets.token_hex(3),
        "variants": {"ru": {"title": "Проверка", "body": "Черновик проверки DEV, не публикуется."},
                     "kk": {"title": "Тексеру", "body": "DEV тексеру жобасы, жарияланбайды."},
                     "en": {"title": "Check", "body": "DEV check draft, not published."}}}, status=201)
    submitted = _ok(call, control, "POST", f"/content/{item['id']}/submit", {"version": item["version"]})
    s, own = call("POST", f"{API}/content/{item['id']}/approve", control, {"version": submitted["version"]})
    _expect(s == 403 and own["code"] == "self_approval", f"an author must not approve their own content {s} {own}")
    archived = _ok(call, control, "POST", f"/content/{item['id']}/archive", {"version": submitted["version"]})
    _expect(archived["externallyPublished"] is False, f"nothing may be published {archived}")
    lead = _ok(call, control, "POST", "/partner-leads", {
        "type": "company", "direction": "home-services", "city": "almaty", "source": "other",
        "organisationName": "DEV smoke synthetic company", "contactName": "DEV smoke synthetic lead",
        "contactEmail": "dev-smoke@example.com", "consentNote": "Synthetic record of the DEV smoke"}, status=201)["lead"]
    erased = _ok(call, control, "POST", f"/partner-leads/{lead['id']}/erase")["lead"]
    _expect(erased["erasedAt"], f"the lead must be erased {erased}")
    step("marketing_content_lead", self_approval_refused=True, lead_erased=True)


def _deep_link(call, step, control):
    code = "smoke-" + secrets.token_hex(5)
    _ok(call, control, "POST", "/deep-links", {"code": code, "target": "home", "vertical": "home_services",
                                               "city": "almaty", "utmSource": "smoke", "utmMedium": "test"}, status=201)
    try:
        s, resolved = call("GET", f"/api/v1/links/{code}")
        _expect(s == 200 and resolved["target"] == "home", f"a guest must resolve the link {s} {resolved}")
    finally:
        _ok(call, control, "POST", f"/deep-links/{code}/deactivate", status=204)
    _expect(call("GET", f"/api/v1/links/{code}")[0] == 404, "a deactivated link must not resolve")
    step("marketing_deep_link", guest_resolve=True, deactivated=True)


def _ai_draft(call, step, control):
    task = _ok(call, control, "POST", "/ai/agents/copywriter/tasks",
               {"action": "copy_draft", "brief": "DEV smoke: a short neutral greeting, no discounts"}, status=201)
    _expect(task["mock"] is True and task["draft"] is True and task["requiresHumanApproval"] is True,
            f"an AI result is a mock draft that a person must approve {task}")
    _ok(call, control, "POST", f"/ai/agent-tasks/{task['id']}/reject", {"note": "DEV smoke"})
    step("marketing_ai", mock=True, needs_human=True)


def run(call, step, control, flag, set_flag):
    """``flag`` and ``set_flag`` read and write one marketing flag; every flag changed here is put back."""
    before = {key: flag(call, control, key) for key in FLAGS}
    try:
        for key in FLAGS:
            set_flag(call, control, key, True)
        _paid_campaign_is_blocked(call, step, control)
        _content_and_lead(call, step, control)
        _deep_link(call, step, control)
        _ai_draft(call, step, control)
        _ok(call, control, "GET", "/dashboard")
    finally:
        for key, enabled in before.items():
            set_flag(call, control, key, enabled)
