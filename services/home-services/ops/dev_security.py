"""Security checks against the deployed Home Services on DEV: who may call the security APIs, the policy second-operator
rule, the incident lifecycle, refused risk-rule changes, a client block with its appeal, the data export, a specialist's
verification with a document, and (HS_CHECK_FRAUD_RULE=1) a fraud rule that opens a case. Same environment as dev_smoke.py.

Signs in two synthetic clients (deleted at the end) and the DEV Control test operator. Leaves on DEV the records that
cannot be removed by design: one rejected policy draft, one closed P3 incident, one lifted restriction with its appeal,
one synthetic company with a specialist and their closed verification requests, and their audit rows.
Prints statuses and counts only, never tokens, phone numbers or response bodies; ends with DEV_HS_SECURITY_RESULT."""
import json
import os
import secrets
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import dev_curated  # noqa: E402
import dev_security_flows as flows  # noqa: E402
import dev_smoke  # noqa: E402  (sets up the Identity helpers from the same environment)

call, kc, ds = dev_smoke.call, dev_smoke.kc, dev_smoke.ds
POLICY = "vendor_review"
CONTROL = "/api/v1/control"
READS = [f"{CONTROL}/security/{p}" for p in
         ("summary", "events", "roles", "fraud-cases", "rules", "incidents", "policies", "deletion-requests")] + [
             f"{CONTROL}/restrictions", f"{CONTROL}/verifications"]
checks = []


def check(name, ok, detail=""):
    checks.append((name, bool(ok)))
    print("CHECK", "PASS" if ok else "FAIL", name, detail, flush=True)


def status(name, want, method, path, token=None, body=None):
    s, b = call(method, path, token, body)
    check(name, s in want, f"status={s}" + (f" code={b['code']}" if isinstance(b, dict) and "code" in b else ""))
    return s, b


def wait_ready():
    """Render Free may be asleep: the first request wakes it."""
    for _ in range(300):
        try:
            if call("GET", "/actuator/health/readiness", timeout=60)[0] == 200:
                return
        except Exception:
            pass
        time.sleep(3)
    raise AssertionError("Home Services never became ready")


def access(a, business, unassigned):
    for path in READS:
        short = path.removeprefix(CONTROL + "/")
        status(f"anonymous refused {short}", {401}, "GET", path)
        status(f"client refused {short}", {403}, "GET", path, a)
        status(f"business refused {short}", {403}, "GET", path, business)
        status(f"control account without operator refused {short}", {403}, "GET", path, unassigned)
    status("forged unsigned token refused", {401}, "GET", READS[0], "eyJhbGciOiJub25lIn0.eyJzdWIiOiJ4In0.")
    status("API token cannot read metrics", {401, 403}, "GET", "/actuator/prometheus", a)
    status("env endpoint closed", {401, 403}, "GET", "/actuator/env", a)


def operator_reads(control):
    for path in READS:
        status(f"operator reads {path.removeprefix(CONTROL + '/')}", {200}, "GET", path, control)


def policies(control):
    s, detail = status("policy history", {200}, "GET", f"{CONTROL}/security/policies/{POLICY}", control)
    if s != 200:
        return
    versions = detail["versions"]
    if any(v["status"] == "PENDING" for v in versions):
        check("policy draft cycle", False, "a pending version already exists; not touched")
        return
    latest = max((v["version"] for v in versions), default=0)
    path = f"{CONTROL}/security/policies/{POLICY}/versions"
    s, detail = status("operator drafts a policy version", {200, 201}, "POST", path, control, {
        "basedOn": latest, "title": "[DEV check] Vendor review", "body": "Synthetic text of an automated DEV check.",
        "reason": "automated DEV security check"})
    if s not in (200, 201):
        return
    version = max(v["version"] for v in detail["versions"])
    decision = f"{path}/{version}/decision"
    status("author cannot approve own version", {403}, "POST", decision, control,
           {"decision": "APPROVED", "reason": "automated DEV security check"})
    s, detail = status("author rejects the draft", {200}, "POST", decision, control,
                       {"decision": "REJECTED", "reason": "automated DEV check finished"})
    if s == 200:
        check("rejected version is not in force",
              not any(v["inForce"] for v in detail["versions"] if v["version"] == version))


def incidents(a, control):
    base = f"{CONTROL}/security/incidents"
    draft = {"title": "[DEV check] Synthetic incident", "category": "OTHER", "severity": "P3",
             "reason": "automated DEV security check"}
    status("client cannot open an incident", {403}, "POST", base, a, draft)
    s, detail = status("operator opens an incident", {201}, "POST", base, control, draft)
    if s != 201:
        return
    one = f"{base}/{detail['incident']['id']}"
    version = detail["incident"]["version"]

    def move(name, want, to, at):
        return status(name, want, "POST", f"{one}/status", control,
                      {"status": to, "reason": "automated DEV check", "version": at})

    move("incident cannot skip to closed", {409}, "CLOSED", version)
    status("unknown assignee refused", {422}, "PUT", f"{one}/assignment", control,
           {"assignee": "nobody", "reason": "automated DEV check", "version": version})
    for to in ("TRIAGED", "CONTAINED", "RESOLVED", "CLOSED"):
        s, detail = move(f"incident moves to {to}", {200}, to, version)
        if s != 200:
            return
        stale, version = version, detail["incident"]["version"]
        if to == "TRIAGED":
            move("stale incident version refused", {409}, "CONTAINED", stale)
    move("closed incident cannot reopen", {409}, "OPEN", version)
    check("timeline records every change", len(detail["timeline"]) >= 5)


def risk_rules(a, control):
    base = f"{CONTROL}/security/rules"
    s, rules = status("operator reads risk rules", {200}, "GET", base, control)
    if s != 200 or not rules:
        return
    check("no rule is enforcing on DEV", not any(r["mode"] == "ENFORCE" for r in rules))
    rule = next((r for r in rules if not r["enforceable"]), None)
    if rule is None:
        check("a non-enforceable rule exists", False)
        return
    path = f"{base}/{rule['key']}"
    body = {"mode": rule["mode"], "threshold": rule["threshold"], "windowMinutes": rule["windowMinutes"],
            "reason": "automated DEV security check", "version": rule["version"]}
    status("client cannot change a rule", {403}, "PUT", path, a, body)
    status("non-enforceable rule cannot enforce", {400}, "PUT", path, control, {**body, "mode": "ENFORCE"})
    status("threshold of one refused", {400}, "PUT", path, control, {**body, "threshold": 1})
    status("stale rule version refused", {409}, "PUT", path, control, {**body, "version": rule["version"] - 1})
    s, history = status("rule history", {200}, "GET", f"{path}/history", control)
    check("refused changes made no new version", s == 200 and history[0]["version"] == rule["version"])


def block_and_appeal(a, b, b_subject, control, phones):
    status("client saves a profile", {200}, "PUT", "/api/v1/me/profile", b, {"displayName": "DEV check"})  # only then a client to Control
    block = f"{CONTROL}/clients/{b_subject}/block"
    internal = "internal-" + secrets.token_hex(6)
    status("client cannot block", {403}, "POST", block, a, {"reason": internal})
    s, _ = status("operator blocks a client", {200}, "POST", block, control,
                  {"reason": internal, "partyNote": "Automated DEV check"})
    if s != 200:
        return
    try:
        s, mine = status("blocked client sees the restriction", {200}, "GET", "/api/v1/me/restrictions", b)
        if s != 200 or not mine:
            check("restriction listed for its owner", False)
            return
        rid = mine[0]["id"]
        check("internal reason is not shown to the client", internal not in json.dumps(mine))
        check("appeal offered", mine[0]["canAppeal"])
        s, other = call("GET", "/api/v1/me/restrictions", a)
        check("another client does not see it", s == 200 and not any(r["id"] == rid for r in other), f"status={s}")
        appeal = f"/api/v1/me/restrictions/{rid}/appeal"
        status("another client cannot appeal it", {404}, "POST", appeal, a, {"message": "not mine"})
        status("owner appeals", {201}, "POST", appeal, b, {"message": "Automated DEV check"})
        status("second appeal refused", {409}, "POST", appeal, b, {"message": "again"})
        s, page = call("GET", f"{CONTROL}/restrictions?pendingAppeal=true&limit=100", control)
        check("operator sees the pending appeal", s == 200 and any(r["id"] == rid for r in page["items"]), f"status={s}")
        status("operator accepts the appeal", {200}, "POST", f"{CONTROL}/restrictions/{rid}/appeal-decision",
               control, {"decision": "accept", "reason": "automated DEV check"})
        s, mine = call("GET", "/api/v1/me/restrictions", b)
        check("restriction lifted after the appeal", s == 200 and mine[0]["liftedAt"], f"status={s}")
    finally:
        s, _ = call("POST", f"{CONTROL}/clients/{b_subject}/unblock", control, {"reason": "automated DEV check"})
        check("client left unblocked", s == 204, f"status={s}")
    s, events = call("GET", f"{CONTROL}/security/events?limit=100", control)
    text = json.dumps(events)
    check("events carry no phone number or token",
          s == 200 and not any(p in text for p in phones) and "eyJ" not in text and internal not in text, f"status={s}")


def data_export(a, b_subject):
    s, doc = status("client exports own data", {200}, "POST", "/api/v1/me/data-export", a)
    if s == 200:
        check("export holds nothing about another account", b_subject not in json.dumps(doc))
    status("own sessions listed", {200}, "GET", "/api/v1/me/security/sessions", a)


def main():
    ds._install_header_and_tolerant_admin()
    dev_smoke.expect(kc.REALM == "zangar-dev", "DEV realm only")
    wait_ready()
    created = []
    try:
        phone_a, tok_a = ds.signin("zangar-client")
        phone_b, tok_b = ds.signin("zangar-client")
        a, b = tok_a["access_token"], tok_b["access_token"]
        partner = kc.create_user("hs-sec-partner", roles=("business",))
        created.append(partner)
        unassigned = kc.create_user("hs-sec-control", roles=("control",))
        created.append(unassigned)
        business = kc.tokens("zangar-business", partner)["access_token"]
        u = kc.tokens("zangar-control", unassigned)["access_token"]
        control = dev_curated.control_token(kc)
        b_subject = kc.verify(b)["sub"]
        access(a, business, u)
        operator_reads(control)
        policies(control)
        incidents(a, control)
        risk_rules(a, control)
        block_and_appeal(a, b, b_subject, control, [phone_a, phone_b])
        data_export(a, b_subject)
        flows.verification(check, status, a, business, control, created)
        if os.environ.get("HS_CHECK_FRAUD_RULE") == "1":
            flows.fraud_rule(check, status, a, kc.verify(a)["sub"], control)
    finally:
        for user in created:
            try:
                kc.delete_user(user)
            except Exception as e:  # the class only: an admin error can quote the user
                print("cleanup failed for a test user:", type(e).__name__)
        print("DEV_CLEANUP_RESULT " + json.dumps(kc.cleanup_issued_users()), flush=True)
        failed = [name for name, ok in checks if not ok]
        print("DEV_HS_SECURITY_RESULT " + json.dumps({"checks": len(checks), "failed": failed}), flush=True)
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
