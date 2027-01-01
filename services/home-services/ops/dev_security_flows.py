"""The longer flows of dev_security.py: a specialist's verification with a real document in object storage, and one
fraud rule that opens a case for a human. Synthetic data only; document links are credentials and are never printed."""
import datetime as dt
import secrets
import time
import urllib.error
import urllib.request

import dev_smoke

call, kc = dev_smoke.call, dev_smoke.kc
PRO = "/api/v1/pro/verifications"
CONTROL = "/api/v1/control"
RULE = "repeated_access_denied"
RULE_KEYS = ("mode", "threshold", "windowMinutes")


def fetch(url):
    """Status and bytes of a plain GET: no Authorization header, whatever access there is comes from the URL."""
    try:
        with urllib.request.urlopen(url, timeout=120) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, b""


def onboard(status, control, business, created):
    """A company with one specialist who can sign in. The company and specialist rows stay on DEV."""
    pro = kc.create_user("hs-sec-pro", roles=("pro",))
    created.append(pro)
    token = kc.tokens("zangar-pro", pro)["access_token"]
    s, partner = status("operator onboards a company", {201}, "POST", f"{CONTROL}/partners", control,
                        {"name": "DEV security check " + secrets.token_hex(3), "memberSubject": kc.verify(business)["sub"]})
    if s != 201:
        return None
    s, _ = status("operator adds a specialist", {200, 201}, "POST", f"{CONTROL}/partners/{partner['id']}/specialists",
                  control, {"name": "DEV check specialist", "memberSubject": kc.verify(token)["sub"]})
    return token if s in (200, 201) else None


def upload(check, status, pro, request, content):
    s, doc = status("specialist reserves a document", {201}, "POST", f"{PRO}/{request}/documents", pro,
                    {"contentType": "image/jpeg", "sizeBytes": len(content)})
    if s != 201:
        return None
    confirm = f"{PRO}/{request}/documents/{doc['documentId']}/confirm"
    status("confirm before upload refused", {409}, "POST", confirm, pro)
    check("document uploaded to storage", dev_smoke.put_object(doc["uploadUrl"], content, "image/jpeg") in (200, 201, 204))
    return doc["documentId"]


def submitted_request(check, status, pro, a, business):
    status("client cannot open a verification", {403}, "POST", PRO, a, {"type": "IDENTITY"})
    s, detail = status("specialist opens a verification", {201}, "POST", PRO, pro, {"type": "IDENTITY"})
    if s != 201:
        return None
    rid = detail["request"]["id"]
    status("submit without a document refused", {409}, "POST", f"{PRO}/{rid}/submit", pro)
    fake = upload(check, status, pro, rid, b"<html>not an image</html>")
    status("a non-image is refused", {409}, "POST", f"{PRO}/{rid}/documents/{fake}/confirm", pro)
    status("unconfirmed document removed", {200}, "DELETE", f"{PRO}/{rid}/documents/{fake}", pro)
    jpeg = dev_smoke.synthetic_jpeg()
    doc = upload(check, status, pro, rid, jpeg)
    status("uploaded document confirmed", {200}, "POST", f"{PRO}/{rid}/documents/{doc}/confirm", pro)
    status("company cannot read a specialist's request", {404}, "GET", f"/api/v1/partner/verifications/{rid}", business)
    status("specialist submits", {200}, "POST", f"{PRO}/{rid}/submit", pro)
    status("no document change after submit", {409}, "DELETE", f"{PRO}/{rid}/documents/{doc}", pro)
    return rid, doc, jpeg


def private_document(check, status, control, a, business, request):
    rid, doc, jpeg = request
    view = f"{CONTROL}/verifications/{rid}/documents/{doc}/view"
    status("client cannot open the document", {403}, "GET", view, a)
    status("company cannot open the document", {403}, "GET", view, business)
    s, link = status("operator opens the document", {200}, "GET", view, control)
    if s == 200:
        check("the link returns the uploaded bytes", fetch(link["url"]) == (200, jpeg))
        check("storage refuses the object without the signature", fetch(link["url"].split("?")[0])[0] >= 400)


def decide(status, control, name, want, rid, action, **fields):
    s, detail = call("GET", f"{CONTROL}/verifications/{rid}", control)
    version = fields.pop("version", detail["request"]["version"] if s == 200 else 0)
    return status(name, want, "POST", f"{CONTROL}/verifications/{rid}/decision", control,
                  {"action": action, "version": version, **fields})


def review(check, status, pro, control, rid):
    decide(status, control, "approval before review refused", {409}, rid, "APPROVE")
    decide(status, control, "review starts", {200}, rid, "START")
    decide(status, control, "stale decision refused", {409}, rid, "REJECT", version=0, reason="automated DEV check")
    decide(status, control, "rejection needs a reason", {422}, rid, "REJECT")
    decide(status, control, "operator rejects", {200}, rid, "REJECT", reason="automated DEV check")
    status("specialist appeals", {200}, "POST", f"{PRO}/{rid}/appeal", pro, {"reason": "automated DEV check"})
    decide(status, control, "appeal review starts", {200}, rid, "START")
    decide(status, control, "appeal rejected", {200}, rid, "REJECT", reason="automated DEV check")
    status("second appeal refused", {409}, "POST", f"{PRO}/{rid}/appeal", pro, {"reason": "again"})
    s, detail = status("specialist resubmits", {201}, "POST", PRO, pro, {"type": "IDENTITY"})
    return detail["request"]["id"] if s == 201 else None


def approval(check, status, pro, control, rid):
    doc = upload(check, status, pro, rid, dev_smoke.synthetic_jpeg())
    status("resubmitted document confirmed", {200}, "POST", f"{PRO}/{rid}/documents/{doc}/confirm", pro)
    status("resubmission sent", {200}, "POST", f"{PRO}/{rid}/submit", pro)
    decide(status, control, "review of the resubmission starts", {200}, rid, "START")
    expires = (dt.datetime.now(dt.timezone.utc) + dt.timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%SZ")
    s, detail = decide(status, control, "operator approves", {200}, rid, "APPROVE", expiresAt=expires)
    check("specialist is verified", s == 200 and detail["specialistVerified"] is True)
    s, detail = decide(status, control, "operator revokes", {200}, rid, "REVOKE", reason="automated DEV check")
    check("badge removed on revocation", s == 200 and detail["specialistVerified"] is False)


def verification(check, status, a, business, control, created):
    pro = onboard(status, control, business, created)
    request = pro and submitted_request(check, status, pro, a, business)
    if not request:
        check("verification flow reached review", False)
        return
    private_document(check, status, control, a, business, request)
    again = review(check, status, pro, control, request[0])
    if again:
        approval(check, status, pro, control, again)


def rule_now(control):
    s, rules = call("GET", f"{CONTROL}/security/rules", control)
    return next((r for r in rules if r["key"] == RULE), None) if s == 200 else None


def set_rule(status, control, name, values):
    rule = rule_now(control)
    return status(name, {200}, "PUT", f"{CONTROL}/security/rules/{RULE}", control,
                  {**values, "reason": "automated DEV security check", "version": rule["version"]})[0] == 200


def await_case(a, subject, control):
    """Denials are kept once per actor and minute and rules run every five minutes, so this takes several minutes."""
    for _ in range(40):
        call("GET", f"{CONTROL}/security/summary", a)  # a refusal of this client, counted by the rule
        s, page = call("GET", f"{CONTROL}/security/fraud-cases?status=OPEN&rule={RULE}&limit=100", control)
        mine = [c for c in page["items"] if c["subjectId"] == subject] if s == 200 else []
        if mine:
            return mine[0]["id"]
        time.sleep(15)
    return None


def fraud_rule(check, status, a, subject, control):
    """Puts one rule on manual review, waits for the case of this client, then puts the rule back."""
    before = rule_now(control)
    if not before or before["mode"] == "ENFORCE":
        check("fraud rule available for the check", False)
        return
    trial = {"mode": "MANUAL_REVIEW", "threshold": 3, "windowMinutes": 10}  # three separate minutes: rare by accident
    if not set_rule(status, control, "rule set to manual review", trial):
        return
    try:
        case = await_case(a, subject, control)
        check("the rule opened a case for this client", case)
        if case:
            path = f"{CONTROL}/security/fraud-cases/{case}"
            status("client cannot decide the case", {403}, "POST", path + "/decision", a,
                   {"decision": "FALSE_POSITIVE", "reason": "not mine to decide"})
            s, detail = status("operator reads the case", {200}, "GET", path, control)
            check("the case explains itself", s == 200 and detail["signals"] and detail["signals"][0]["facts"])
            decision = {"decision": "FALSE_POSITIVE", "reason": "automated DEV check"}
            status("operator closes the case", {200}, "POST", path + "/decision", control, decision)
            status("a closed case stays closed", {409}, "POST", path + "/decision", control, decision)
            status("the client is not restricted by the rule", {200}, "GET", "/api/v1/me/profile", a)
    finally:
        set_rule(status, control, "rule put back", {k: before[k] for k in RULE_KEYS})
