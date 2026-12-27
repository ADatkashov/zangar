import base64
import datetime
import io
import json
import plistlib
import shutil
import subprocess
import tempfile
import unittest
import urllib.error
from pathlib import Path

from scripts.ios import asc_signing as asc
from scripts.ios import prod_config
from scripts.ios.affected_apps import APPS, affected
from scripts.ios.green_main import covering, state, superseded, wait


def openssl(*args, data=None):
    return subprocess.run(["openssl", *args], input=data, capture_output=True, check=True).stdout


class FakeClient:
    """In-memory App Store Connect: enough of the resources `prepare` touches."""

    def __init__(self, apps=(), certs=()):
        self.store = {"bundleIds": [], "certificates": list(certs), "profiles": [], "bundleIdCapabilities": [],
                      "apps": [{"attributes": {"bundleId": b}} for b in apps]}
        self.calls = []

    def list(self, path, query=None):
        return list(self.store[path.rsplit("/", 1)[1]])

    def request(self, method, path, body=None):
        self.calls.append((method, path))
        if method == "DELETE":
            self.store["profiles"] = [p for p in self.store["profiles"] if not path.endswith(p["id"])]
            return {}
        owner = path.split("/")[3]
        return {"data": [c for c in self.store["bundleIdCapabilities"] if c["owner"] == owner]}

    def create(self, resource, attributes, relationships=None):
        item = {"id": f"{resource}-{len(self.calls)}", "attributes": dict(attributes),
                "relationships": relationships or {}}
        self.calls.append(("POST", resource))
        if resource == "bundleIdCapabilities":
            item["owner"] = relationships["bundleId"]["data"]["id"]
        if resource == "profiles":
            item["attributes"].update(profileState="ACTIVE", uuid="U")
        self.store[resource].append(item)
        return item

    def posts(self):
        return [path for method, path in self.calls if method == "POST"]


class PrepareTest(unittest.TestCase):
    def setUp(self):
        self.original = asc.ensure_certificate
        asc.ensure_certificate = lambda client, key: {"id": "cert-1"}
        self.addCleanup(setattr, asc, "ensure_certificate", self.original)

    def test_registers_everything_once_and_reports_missing_records(self):
        client = FakeClient(apps=["kz.zangar.client.dev"])
        ready, missing = asc.prepare(client, "key", ["client", "pro"], "dev")
        self.assertEqual((["client"], ["pro"]), (ready, missing))
        self.assertEqual(["kz.zangar.client.dev", "kz.zangar.pro.dev"],
                         [b["attributes"]["identifier"] for b in client.store["bundleIds"]])
        first = client.posts()
        self.assertEqual(2, first.count("profiles"))
        asc.prepare(client, "key", ["client", "pro"], "dev")
        self.assertEqual(first, client.posts(), "a second run must be idempotent")

    def test_profile_of_a_rotated_certificate_is_replaced(self):
        client = FakeClient()
        asc.prepare(client, "key", ["client"], "dev")
        asc.ensure_certificate = lambda client, key: {"id": "cert-2"}
        asc.prepare(client, "key", ["client"], "dev")
        self.assertEqual(1, len(client.store["profiles"]))
        self.assertIn("DELETE", [m for m, _ in client.calls])

    def test_bundle_ids(self):
        self.assertEqual("kz.zangar.control.dev", asc.bundle_id("control", "dev"))
        self.assertEqual("kz.zangar.control", asc.bundle_id("control", "prod"))


@unittest.skipUnless(shutil.which("openssl"), "openssl not installed")
class CryptoTest(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir)

    def test_es256_jwt_verifies_with_openssl(self):
        key = self.dir / "asc.p8"
        openssl("genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out", str(key))
        token = asc.make_jwt(key, "KID", "ISS", now=1000)
        head, claims, signature = token.split(".")
        payload = json.loads(base64.urlsafe_b64decode(claims + "=="))
        self.assertEqual("appstoreconnect-v1", payload["aud"])
        self.assertLessEqual(payload["exp"] - payload["iat"], 1200)
        raw = base64.urlsafe_b64decode(signature + "==")
        self.assertEqual(64, len(raw))

        def integer(value):
            body = value.lstrip(b"\0") or b"\0"
            body = b"\0" + body if body[0] & 0x80 else body
            return b"\x02" + bytes([len(body)]) + body

        body = integer(raw[:32]) + integer(raw[32:])
        (self.dir / "sig").write_bytes(b"\x30" + bytes([len(body)]) + body)
        (self.dir / "pub").write_bytes(openssl("pkey", "-in", str(key), "-pubout"))
        openssl("dgst", "-sha256", "-verify", str(self.dir / "pub"), "-signature", str(self.dir / "sig"),
                data=f"{head}.{claims}".encode())

    def test_certificate_is_matched_to_the_private_key(self):
        def cert(name, expires):
            key = self.dir / f"{name}.key"
            openssl("genrsa", "-out", str(key), "2048")
            der = openssl("req", "-new", "-x509", "-key", str(key), "-subj", "/CN=t", "-days", "2",
                          "-outform", "DER")
            return key, {"id": name, "attributes": {"certificateContent": base64.b64encode(der).decode(),
                                                    "certificateType": "DISTRIBUTION",
                                                    "expirationDate": expires}}
        mine, mine_cert = cert("mine", "2999-01-01T00:00:00.000+00:00")
        _, other = cert("other", "2999-01-01T00:00:00.000+00:00")
        client = FakeClient(certs=[other, mine_cert])
        self.assertEqual("mine", asc.find_certificate(client, mine)["id"])
        self.assertEqual("mine", asc.ensure_certificate(client, mine)["id"])
        self.assertEqual([], client.posts())
        mine_cert["attributes"]["expirationDate"] = "2000-01-01T00:00:00.000+00:00"
        self.assertIsNone(asc.find_certificate(client, mine))


class OutputTest(unittest.TestCase):
    def test_dev_export_is_internal_testing_only(self):
        args = ("kz.zangar.client.dev", "TEAM", "Apple Distribution", "P")
        dev = plistlib.loads(asc.export_options(*args, "dev"))
        self.assertIs(True, dev["testFlightInternalTestingOnly"])
        self.assertEqual("app-store-connect", dev["method"])
        self.assertEqual("export", dev["destination"])
        self.assertFalse(dev["manageAppVersionAndBuildNumber"])
        self.assertIs(False, plistlib.loads(asc.export_options(*args, "prod"))["testFlightInternalTestingOnly"])

    def test_signing_xcconfig(self):
        text = asc.signing_xcconfig("kz.zangar.pro.dev", "TEAM", "Apple Distribution", "Name")
        for line in ("APP_BUNDLE_ID = kz.zangar.pro.dev", "CODE_SIGN_STYLE = Manual",
                     "DEVELOPMENT_TEAM = TEAM", "PROVISIONING_PROFILE_SPECIFIER = Name"):
            self.assertIn(line, text.splitlines())

    def test_upload_never_reports_false_success(self):
        self.assertTrue(asc.upload_succeeded(0, "UPLOAD SUCCEEDED with no errors"))
        self.assertFalse(asc.upload_succeeded(0, "UPLOAD FAILED"))
        self.assertFalse(asc.upload_succeeded(0, ""))
        self.assertFalse(asc.upload_succeeded(1, "UPLOAD SUCCEEDED"))

    def test_missing_secrets_skips_and_says_not_published(self):
        env = {name: "x" for name in asc.SECRET_NAMES}
        self.assertEqual([], asc.missing_secrets(env))
        env["ASC_KEY_ID"] = " "
        self.assertEqual(["ASC_KEY_ID"], asc.missing_secrets(env))

    def test_api_errors_do_not_leak_the_token(self):
        def opener(request, timeout):
            body = io.BytesIO(b'{"errors":[{"detail":"nope"}]}')
            raise urllib.error.HTTPError(request.full_url, 403, "Forbidden", {}, body)
        with self.assertRaises(asc.SigningError) as caught:
            asc.Client(lambda: "SECRET-TOKEN", opener).request("GET", "/v1/apps")
        self.assertIn("403 nope", str(caught.exception))
        self.assertNotIn("SECRET-TOKEN", str(caught.exception))

    def test_expiry_margin(self):
        now = datetime.datetime(2026, 1, 1, tzinfo=datetime.timezone.utc)
        attributes = {"expirationDate": "2026-01-10T00:00:00.000+00:00"}
        self.assertTrue(asc.not_expired(attributes, now=now))
        self.assertFalse(asc.not_expired(attributes, days=14, now=now))


class AffectedTest(unittest.TestCase):
    def test_selection(self):
        self.assertEqual(["pro"], affected(["apps/zangar_pro/ios/Runner/Info.plist"]))
        self.assertEqual([], affected(["apps/zangar_pro/android/build.gradle", "apps/zangar_pro/README.md",
                                       "apps/zangar_client/test/a.dart", "docs/x.md"]))
        self.assertEqual(list(APPS), affected(["packages/zangar_push/lib/a.dart"]))
        self.assertEqual(["client", "pro"], affected(["packages/zangar_calendar/ios/a.swift"]))
        self.assertEqual(list(APPS), affected(["packages/zangar_device/lib/a.dart"]))
        self.assertEqual([], affected(["packages/zangar_device/android/src/main/java/InboxActivity.java"]))
        self.assertEqual(list(APPS), affected(["scripts/ios/sim_smoke.sh"]))
        self.assertEqual([], affected(["scripts/ios/green_main.py", "scripts/ios/asc_signing.py"]))


def run(number=1, status="completed", conclusion="success", sha="a"):
    return {"run_number": number, "run_attempt": 1, "status": status, "conclusion": conclusion, "head_sha": sha}


class GreenMainTest(unittest.TestCase):
    def check(self, runs, optional=()):
        clock = iter(range(0, 100000, 100))
        return wait("o/r", "a", ["architecture.yml"], list(optional), [], timeout=500,
                    fetch=lambda r, w, s=None: runs.get(w, []), sleep=lambda s: None, now=lambda: next(clock))[0]

    def test_required_fails_closed(self):
        self.assertTrue(self.check({"architecture.yml": [run()]}))
        self.assertFalse(self.check({}))
        self.assertFalse(self.check({"architecture.yml": [run(conclusion="failure")]}))
        self.assertFalse(self.check({"architecture.yml": [run(status="in_progress", conclusion=None)]}))

    def test_optional_may_be_absent_but_not_red(self):
        ok = {"architecture.yml": [run()]}
        self.assertTrue(self.check(ok, ["ios.yml"]))
        self.assertFalse(self.check({**ok, "ios.yml": [run(conclusion="failure")]}, ["ios.yml"]))

    def test_states_and_superseded(self):
        self.assertEqual("missing", state([]))
        self.assertTrue(superseded([run(2, sha="b"), run(1)], "a"))
        self.assertFalse(superseded([run(2, sha="b", conclusion="failure"), run(1)], "a"))


class CoveringRunTest(unittest.TestCase):
    @staticmethod
    def run_of(number, sha, conclusion, status="completed"):
        return {"run_number": number, "run_attempt": 1, "head_sha": sha, "status": status,
                "conclusion": conclusion, "created_at": f"2026-12-25T00:{number:02d}:00Z"}

    def test_later_merges_do_not_move_the_verdict(self):
        runs = [self.run_of(1, "a", "success"), self.run_of(3, "c", None, "in_progress")]
        self.assertEqual("success", covering(runs, "a", "2026-12-25T00:01:00Z"))
        # no run for "b": the last one before its push speaks, not the newer one
        self.assertEqual("success", covering(runs, "b", "2026-12-25T00:02:00Z"))

    def test_cancelled_run_is_answered_by_its_replacement(self):
        runs = [self.run_of(1, "a", "cancelled"), self.run_of(2, "b", None, "in_progress")]
        self.assertEqual("pending", covering(runs, "a", "2026-12-25T00:01:00Z"))
        runs[1] = self.run_of(2, "b", "failure")
        self.assertEqual("failed", covering(runs, "a", "2026-12-25T00:01:00Z"))
        self.assertEqual("failed", covering(runs[:1], "a", "2026-12-25T00:01:00Z"))

    def test_earlier_failure_still_blocks_and_no_history_fails_closed(self):
        runs = [self.run_of(1, "a", "failure"), self.run_of(3, "c", "success")]
        self.assertEqual("failed", covering(runs, "b", "2026-12-25T00:02:00Z"))
        self.assertEqual("missing", covering(runs, "z", "2026-12-24T00:00:00Z"))


class ProdConfigTest(unittest.TestCase):
    good = {name: f"https://{name.lower().replace('_', '-')}.example.kz/x" for name in prod_config.REQUIRED}

    def test_accepts_prod_and_rejects_dev_or_missing(self):
        self.assertEqual([], prod_config.problems(self.good))
        self.assertEqual(len(prod_config.REQUIRED), len(prod_config.problems({})))
        for bad in ("https://zangar-identity-dev.onrender.com/realms/zangar", "http://a.example.kz",
                    "https://id.example.kz/realms/zangar-dev", "https://dev.example.kz", "https://localhost",
                    "https://pub-237f2a01acb04791aad25708c16f3d8a.r2.dev/k.pmtiles"):
            self.assertEqual(1, len(prod_config.problems({**self.good, "PROD_IDENTITY_ISSUER": bad})), bad)

    def test_foreign_firebase_config_is_removed(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "ios/Runner/GoogleService-Info.plist"
            path.parent.mkdir(parents=True)
            path.write_bytes(plistlib.dumps({"BUNDLE_ID": "kz.zangar.client.dev"}))
            self.assertTrue(prod_config.drop_foreign_firebase(tmp, "kz.zangar.client"))
            self.assertFalse(path.exists())


if __name__ == "__main__":
    unittest.main()
