"""Run the Business application lifecycle against DEV using synthetic identities and storage."""
import json
import secrets
import urllib.error
import urllib.request
from pathlib import Path
from uuid import uuid4

import dev_demo as demo
import dev_smoke as smoke
from test_native_otp import post, request

APP = "/api/v1/business-onboarding"
CONTROL = "/api/v1/control/business-applications"
PARTNER = "/api/v1/partner/services"
CLIENT = "zangar-business"


def call(method, path, token=None, body=None, *, key=None, expected=200):
    status, value = smoke.call(method, path, token, body, key=key)
    if status != expected:
        code = value.get("code") if isinstance(value, dict) else None
        raise AssertionError(f"{method} {path} returned {status}; expected {expected}; error={code}")
    return value


def native_sign_in(phone):
    kc = smoke.kc
    redirect = kc.REDIRECT[CLIENT]
    status, challenge, _, verifier = request(phone, client=CLIENT, redirect=redirect)
    assert status == 200 and challenge["code_length"] == 6, "native OTP request failed"
    code = kc.sms_code(phone)
    status, response, headers = post("verify", {"txn": challenge["txn"], "code": code})
    assert status == 200 and "Set-Cookie" not in headers, "native OTP verification failed"
    status, result, _ = kc.token(CLIENT, response["code"], verifier, redirect)
    assert status == 200, "authorization-code exchange failed"
    tokens = json.loads(result)
    claims = kc.verify(tokens["access_token"])
    assert claims["azp"] == CLIENT and not set(claims["roles"]) & {"business", "pro", "control"}
    return tokens


def fixture_identifier():
    while True:
        digits = [secrets.randbelow(10) for _ in range(11)]
        digits[0] = 2
        checksum = sum(digit * weight for weight, digit in enumerate(digits, 1)) % 11
        if checksum < 10:
            return "".join(map(str, digits + [checksum]))


def upload_logo(token):
    image = (Path(__file__).resolve().parents[3] / "apps/zangar_business/assets/welcome_briefcase.png").read_bytes()
    request = urllib.request.Request(
        smoke.HS + APP + "/logo", method="PUT", data=image,
        headers={"Authorization": "Bearer " + token, "Content-Type": "image/png"},
    )
    try:
        with urllib.request.urlopen(request, timeout=120) as response:
            assert json.load(response)["hasLogo"], "logo was not saved"
        url = call("GET", APP + "/logo", token)["url"]
        with urllib.request.urlopen(url, timeout=120) as response:
            assert response.read() == image, "storage returned different data"
    except urllib.error.URLError:
        raise AssertionError("DEV storage round trip failed") from None


def cleanup(operator):
    kc = smoke.kc
    try:
        status, _ = kc.adm("DELETE", f"/users/{operator['id']}")
        assert status in (204, 404), "synthetic Control account cleanup failed"
    finally:
        assert kc.cleanup_issued_users()["left"] == 0, "synthetic enrollment accounts remain"


def main():
    kc = smoke.kc
    assert kc.REALM == "zangar-dev", "synthetic scenario is restricted to DEV"
    smoke.ds._install_header_and_tolerant_admin()
    demo.wait_ready()
    phone = kc.new_phone()
    assert not kc.users_by_phone(phone), "synthetic number already exists"
    operator = kc.create_user("hs-business-onboarding-control", roles=("control",))
    try:
        tokens = native_sign_in(phone)
        applicant = tokens["access_token"]
        control = kc.tokens("zangar-control", operator)["access_token"]
        call("GET", APP, expected=401)
        call("GET", PARTNER, applicant, expected=403)
        call("GET", CONTROL, applicant, expected=403)
        setup = call("GET", APP + "/setup", applicant)
        assert setup["policy"]["testOnly"] is True
        call("PUT", APP + "/representative", applicant, {
            "firstName": "DEV", "lastName": "Applicant", "policyVersion": setup["policy"]["version"],
        })
        call("PUT", APP + "/company", applicant, {
            "legalForm": "LLP", "registrationNumber": fixture_identifier(),
            "officialName": "DEV Onboarding Fixture", "sector": "home-services",
        })
        profile = {
            "tradeName": "DEV Onboarding Fixture", "description": "Synthetic household-services company",
            "city": "almaty", "address": "DEV fixture address", "phone": phone,
        }
        call("PUT", APP + "/profile", applicant, profile)
        upload_logo(applicant)

        key = str(uuid4())
        submitted = call("POST", APP + "/submit", applicant, key=key)
        assert submitted["status"] == "SUBMITTED"
        assert call("POST", APP + "/submit", applicant, key=key)["submittedAt"] == submitted["submittedAt"]
        path = CONTROL + "/" + submitted["id"] + "/decision"
        stamp = submitted["submissionId"]
        call("POST", path, applicant, {"action": "APPROVE", "submissionId": stamp}, expected=403)
        call("POST", path, control, {"action": "START", "submissionId": stamp})
        call("POST", path, control, {
            "action": "REJECT", "submissionId": stamp, "reason": "Verify the address",
            "corrections": ["Provide the corrected fixture address"],
        })
        assert call("GET", APP, applicant)["status"] == "REJECTED"
        call("POST", APP + "/edit", applicant)
        profile["address"] = "Corrected DEV fixture address"
        call("PUT", APP + "/profile", applicant, profile)
        second = call("POST", APP + "/submit", applicant, key=str(uuid4()))
        second_stamp = second["submissionId"]
        call("POST", path, control, {"action": "START", "submissionId": second_stamp})
        call("POST", path, control, {"action": "APPROVE", "submissionId": second_stamp}, expected=400)
        active = call("POST", path, control, {
            "action": "APPROVE", "submissionId": second_stamp, "authorityVerified": True,
        })
        assert active["status"] == "ACTIVE" and active["partnerId"]
        status, body, _ = kc.refresh(CLIENT, tokens["refresh_token"])
        assert status == 200, "activation session did not refresh"
        fresh = json.loads(body)["access_token"]
        assert "business" not in kc.verify(fresh)["roles"], "applicant received an unexpected platform role"
        assert call("GET", APP, fresh)["status"] == "ACTIVE"
        call("GET", PARTNER, fresh)
        history = call("GET", CONTROL + "/" + submitted["id"] + "/history", control)
        assert [event["status"] for event in history] == [
            "SUBMITTED", "UNDER_REVIEW", "REJECTED", "DRAFT",
            "SUBMITTED", "UNDER_REVIEW", "APPROVED", "ACTIVE",
        ]
        print("DEV_BUSINESS_RESULT: new OTP, private logo round trip, permission checks, rejection, resubmission and activation passed")
    finally:
        cleanup(operator)


if __name__ == "__main__":
    main()
