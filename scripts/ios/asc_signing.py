#!/usr/bin/env python3
"""App Store Connect signing and TestFlight upload, stdlib + openssl (+ Apple tools on macOS).

  secrets  report whether every signing secret is present (never prints values)
  prepare  account level, run ONCE per workflow before the build matrix: register bundle ids,
           enable Push, ensure a distribution certificate and App Store profiles, check app records
  install  per app on macOS: keychain, profile, Signing.xcconfig, ExportOptions.plist (read-only API)
  upload   upload the built IPA to TestFlight
  cleanup  remove keychain, keys, profiles and generated files

It never calls App Store submission / review endpoints.
"""
import argparse
import base64
import datetime
import json
import os
import pathlib
import plistlib
import secrets
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com"
SECRET_NAMES = ("APPLE_TEAM_ID", "ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_KEY_P8_BASE64",
                "IOS_DIST_PRIVATE_KEY_BASE64")
APPS = {"client": "ZANGAR Client", "business": "ZANGAR Business", "pro": "ZANGAR Pro",
        "control": "ZANGAR Control"}
CERT_TYPES = {"DISTRIBUTION": "Apple Distribution", "IOS_DISTRIBUTION": "iPhone Distribution"}


class SigningError(Exception):
    pass


def bundle_id(app, flavor):
    return f"kz.zangar.{app}" + (".dev" if flavor == "dev" else "")


def missing_secrets(env):
    return [n for n in SECRET_NAMES if not env.get(n, "").strip()]


def run(cmd, data=None):
    proc = subprocess.run(cmd, input=data, capture_output=True)
    if proc.returncode != 0:
        # Only the tool name and stderr: arguments may carry passwords.
        raise SigningError(f"{cmd[0]} {cmd[1]} failed: {proc.stderr.decode(errors='replace').strip()[:500]}")
    return proc.stdout


def write_private(path, data):
    path = pathlib.Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "wb") as handle:
        handle.write(data)
    return path


def decode_secret(env, name):
    try:
        return base64.b64decode("".join(env[name].split()), validate=True)
    except (KeyError, ValueError):
        raise SigningError(f"{name} is not valid base64") from None


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(signature, size=32):
    """DER ECDSA-Sig-Value -> fixed width r||s, as JWS ES256 requires."""
    def read(buf, pos, tag):
        if buf[pos] != tag:
            raise SigningError("unexpected ECDSA signature encoding")
        length, pos = buf[pos + 1], pos + 2
        if length & 0x80:
            count = length & 0x7F
            length, pos = int.from_bytes(buf[pos:pos + count], "big"), pos + count
        return buf[pos:pos + length], pos + length

    body, _ = read(signature, 0, 0x30)
    r, pos = read(body, 0, 0x02)
    s, _ = read(body, pos, 0x02)
    return b"".join(int.from_bytes(v, "big").to_bytes(size, "big") for v in (r, s))


def make_jwt(key_path, key_id, issuer_id, now=None):
    now = int(time.time() if now is None else now)
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    claims = {"iss": issuer_id, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    signing_input = ".".join(b64url(json.dumps(p, separators=(",", ":")).encode()) for p in (header, claims))
    der = run(["openssl", "dgst", "-sha256", "-sign", str(key_path)], signing_input.encode())
    return f"{signing_input}.{b64url(der_to_raw(der))}"


class Client:
    def __init__(self, token, opener=urllib.request.urlopen):
        self.token, self.opener = token, opener

    def request(self, method, path, body=None, query=None):
        url = path if path.startswith(API) else API + path
        if query:
            url += "?" + urllib.parse.urlencode(query)
        request = urllib.request.Request(
            url, method=method, data=None if body is None else json.dumps(body).encode(),
            headers={"Authorization": f"Bearer {self.token()}", "Content-Type": "application/json"})
        try:
            with self.opener(request, timeout=60) as response:
                raw = response.read()
        except urllib.error.HTTPError as error:
            try:
                detail = "; ".join(e.get("detail", e.get("title", "")) for e in json.load(error)["errors"])
            except Exception:  # non-JSON error body
                detail = ""
            raise SigningError(f"App Store Connect {method} {urllib.parse.urlsplit(url).path}: "
                               f"HTTP {error.code} {detail}".strip()) from None
        return json.loads(raw) if raw else {}

    def list(self, path, query=None):
        page = self.request("GET", path, query={**(query or {}), "limit": "200"})
        data = list(page.get("data", []))
        while page.get("links", {}).get("next"):
            page = self.request("GET", page["links"]["next"])
            data += page.get("data", [])
        return data

    def create(self, resource, attributes, relationships=None):
        data = {"type": resource, "attributes": attributes}
        if relationships:
            data["relationships"] = relationships
        return self.request("POST", f"/v1/{resource}", {"data": data})["data"]


def find_bundle(client, identifier):
    # The identifier filter also matches longer ids, so compare exactly.
    found = client.list("/v1/bundleIds", {"filter[identifier]": identifier})
    return next((b for b in found if b["attributes"]["identifier"] == identifier), None)


def ensure_bundle(client, app, flavor):
    identifier = bundle_id(app, flavor)
    bundle = find_bundle(client, identifier)
    if not bundle:
        name = APPS[app] + (" Dev" if flavor == "dev" else "")
        bundle = client.create("bundleIds", {"identifier": identifier, "name": name, "platform": "IOS"})
        print(f"registered bundle id {identifier}")
    capabilities = client.request("GET", f"/v1/bundleIds/{bundle['id']}/bundleIdCapabilities").get("data", [])
    if not any(c["attributes"]["capabilityType"] == "PUSH_NOTIFICATIONS" for c in capabilities):
        client.create("bundleIdCapabilities", {"capabilityType": "PUSH_NOTIFICATIONS"},
                      {"bundleId": {"data": {"type": "bundleIds", "id": bundle["id"]}}})
        print(f"enabled Push Notifications for {identifier}")
    return bundle


def public_key_of_private(key_path):
    return run(["openssl", "pkey", "-in", str(key_path), "-pubout"]).strip()


def public_key_of_cert(der):
    return run(["openssl", "x509", "-inform", "DER", "-noout", "-pubkey"], der).strip()


def not_expired(attributes, days=0, now=None):
    expires = attributes.get("expirationDate")
    if not expires:
        return True
    now = now or datetime.datetime.now(datetime.timezone.utc)
    parsed = datetime.datetime.fromisoformat(expires.replace("Z", "+00:00"))
    return parsed > now + datetime.timedelta(days=days)


def find_certificate(client, key_path):
    wanted = public_key_of_private(key_path)
    matches = []
    for cert in client.list("/v1/certificates", {"filter[certificateType]": ",".join(CERT_TYPES)}):
        attributes = cert["attributes"]
        content = attributes.get("certificateContent")
        if content and not_expired(attributes) and public_key_of_cert(base64.b64decode(content)) == wanted:
            matches.append(cert)
    return max(matches, key=lambda c: c["attributes"].get("expirationDate") or "", default=None)


def ensure_certificate(client, key_path):
    cert = find_certificate(client, key_path)
    if cert:
        return cert
    csr = run(["openssl", "req", "-new", "-key", str(key_path), "-subj", "/CN=ZANGAR CI/O=ZANGAR/C=KZ"]).decode()
    try:
        cert = client.create("certificates", {"certificateType": "DISTRIBUTION", "csrContent": csr})
    except SigningError as error:
        raise SigningError(f"{error}. Cannot create a distribution certificate: the API key needs the Admin "
                           "role, and Apple limits how many may exist (revoke an unused one).") from None
    print("created a new Apple Distribution certificate")
    return cert


def profile_name(identifier):
    return f"ZANGAR CI AppStore {identifier}"


def find_profile(client, identifier, cert_id):
    """-> (usable profile or None, stale profiles of the same name)."""
    name = profile_name(identifier)
    usable, stale = None, []
    for profile in client.list("/v1/profiles", {"filter[name]": name, "include": "certificates"}):
        attributes = profile["attributes"]
        if attributes["name"] != name:
            continue
        certs = profile.get("relationships", {}).get("certificates", {}).get("data", [])
        if (attributes.get("profileState") == "ACTIVE" and not_expired(attributes, days=14)
                and any(c["id"] == cert_id for c in certs)):
            usable = profile
        else:
            stale.append(profile)
    return usable, stale


def ensure_profile(client, bundle, identifier, cert_id):
    usable, stale = find_profile(client, identifier, cert_id)
    for profile in stale:
        client.request("DELETE", f"/v1/profiles/{profile['id']}")
    if usable:
        return usable
    profile = client.create(
        "profiles", {"name": profile_name(identifier), "profileType": "IOS_APP_STORE"},
        {"bundleId": {"data": {"type": "bundleIds", "id": bundle["id"]}},
         "certificates": {"data": [{"type": "certificates", "id": cert_id}]}})
    print(f"created App Store profile for {identifier}")
    return profile


def has_app_record(client, identifier):
    found = client.list("/v1/apps", {"filter[bundleId]": identifier})
    return any(a["attributes"]["bundleId"] == identifier for a in found)


def prepare(client, key_path, apps, flavor):
    """-> (apps ready to build, apps without an App Store Connect record)."""
    cert = ensure_certificate(client, key_path)
    ready, missing = [], []
    for app in apps:
        identifier = bundle_id(app, flavor)
        ensure_profile(client, ensure_bundle(client, app, flavor), identifier, cert["id"])
        (ready if has_app_record(client, identifier) else missing).append(app)
    return ready, missing


def signing_xcconfig(identifier, team, identity, name):
    return (f"APP_BUNDLE_ID = {identifier}\n"
            "CODE_SIGN_STYLE = Manual\n"
            f"DEVELOPMENT_TEAM = {team}\n"
            f"CODE_SIGN_IDENTITY = {identity}\n"
            f"CODE_SIGN_IDENTITY[sdk=iphoneos*] = {identity}\n"
            f"PROVISIONING_PROFILE_SPECIFIER = {name}\n")


def export_options(identifier, team, identity, name, flavor):
    options = {
        "method": "app-store-connect",
        "destination": "export",
        "signingStyle": "manual",
        "teamID": team,
        "signingCertificate": identity,
        "provisioningProfiles": {identifier: name},
        "manageAppVersionAndBuildNumber": False,
        "uploadSymbols": True,
        # DEV builds can never be offered to external testers or the public App Store.
        "testFlightInternalTestingOnly": flavor == "dev",
    }
    return plistlib.dumps(options)


def profile_dirs():
    home = pathlib.Path.home()
    return [home / "Library/Developer/Xcode/UserData/Provisioning Profiles",
            home / "Library/MobileDevice/Provisioning Profiles"]


def private_keys_dir():
    return pathlib.Path.home() / ".appstoreconnect/private_keys"


def install_keychain(work, key_path, cert_der):
    pem = write_private(work / "cert.pem", run(["openssl", "x509", "-inform", "DER"], cert_der))
    p12, p12_password, password = work / "identity.p12", secrets.token_hex(24), secrets.token_hex(24)
    os.environ["P12_PASSWORD"] = p12_password
    # 3DES/SHA1 is the container format macOS `security` can import from both OpenSSL 3 and LibreSSL.
    run(["openssl", "pkcs12", "-export", "-inkey", str(key_path), "-in", str(pem), "-out", str(p12),
         "-keypbe", "PBE-SHA1-3DES", "-certpbe", "PBE-SHA1-3DES", "-macalg", "sha1",
         "-passout", "env:P12_PASSWORD"])
    keychain = str(work / "signing.keychain-db")
    run(["security", "create-keychain", "-p", password, keychain])
    run(["security", "set-keychain-settings", "-lut", "21600", keychain])
    run(["security", "unlock-keychain", "-p", password, keychain])
    run(["security", "import", str(p12), "-k", keychain, "-P", p12_password, "-T", "/usr/bin/codesign",
         "-T", "/usr/bin/security"])
    run(["security", "set-key-partition-list", "-S", "apple-tool:,apple:,codesign:", "-s", "-k", password, keychain])
    existing = run(["security", "list-keychains", "-d", "user"]).decode().split()
    run(["security", "list-keychains", "-d", "user", "-s", keychain, *[k.strip('"') for k in existing]])
    if b"0 valid identities" in run(["security", "find-identity", "-v", "-p", "codesigning", keychain]):
        raise SigningError("the imported certificate is not a valid signing identity")
    p12.unlink()


def install(client, key_path, work, app, flavor, team):
    identifier = bundle_id(app, flavor)
    cert = find_certificate(client, key_path)
    if not cert:
        raise SigningError("no distribution certificate matches the private key; run prepare first")
    profile, _ = find_profile(client, identifier, cert["id"])
    if not profile:
        raise SigningError(f"no usable profile for {identifier}; run prepare first")
    install_keychain(work, key_path, base64.b64decode(cert["attributes"]["certificateContent"]))
    content = base64.b64decode(profile["attributes"]["profileContent"])
    for directory in profile_dirs():
        write_private(directory / f"{profile['attributes']['uuid']}.mobileprovision", content)
    write_private(work / "profile-uuid", profile["attributes"]["uuid"].encode())
    identity = CERT_TYPES[cert["attributes"]["certificateType"]]
    name = profile["attributes"]["name"]
    pathlib.Path(f"apps/zangar_{app}/ios/Flutter/Signing.xcconfig").write_text(
        signing_xcconfig(identifier, team, identity, name))
    (work / "ExportOptions.plist").write_bytes(export_options(identifier, team, identity, name, flavor))


def upload_succeeded(returncode, output):
    """altool has exited 0 on failed uploads before, so require its success line too."""
    if returncode != 0 or "UPLOAD FAILED" in output or "ERROR ITMS" in output:
        return False
    return "UPLOAD SUCCEEDED" in output or "No errors uploading" in output


def upload(env, ipa_dir):
    ipas = sorted(pathlib.Path(ipa_dir).glob("*.ipa"))
    if len(ipas) != 1:
        raise SigningError(f"expected exactly one IPA in {ipa_dir}, found {len(ipas)}")
    key_file = private_keys_dir() / f"AuthKey_{env['ASC_KEY_ID']}.p8"
    write_private(key_file, decode_secret(env, "ASC_KEY_P8_BASE64"))
    try:
        proc = subprocess.run(["xcrun", "altool", "--upload-app", "-f", str(ipas[0]), "-t", "ios",
                               "--apiKey", env["ASC_KEY_ID"], "--apiIssuer", env["ASC_ISSUER_ID"]],
                              capture_output=True, text=True)
    finally:
        key_file.unlink()
    output = proc.stdout + proc.stderr
    print(output)
    if not upload_succeeded(proc.returncode, output):
        raise SigningError("TestFlight upload failed (see altool output above)")


def cleanup(work, app):
    keychain = work / "signing.keychain-db"
    if keychain.exists():
        subprocess.run(["security", "delete-keychain", str(keychain)], capture_output=True)
    uuid_file = work / "profile-uuid"
    if uuid_file.exists():
        for directory in profile_dirs():
            (directory / f"{uuid_file.read_text()}.mobileprovision").unlink(missing_ok=True)
    pathlib.Path(f"apps/zangar_{app}/ios/Flutter/Signing.xcconfig").unlink(missing_ok=True)
    if private_keys_dir().exists():
        for key in private_keys_dir().glob("AuthKey_*.p8"):
            key.unlink()
    shutil.rmtree(work, ignore_errors=True)


def output(name, value):
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a") as handle:
            handle.write(f"{name}={value}\n")


def summary(text):
    print(text)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as handle:
            handle.write(text + "\n")


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=("secrets", "prepare", "install", "upload", "cleanup"))
    parser.add_argument("--apps", help="JSON list of app keys (prepare)")
    parser.add_argument("--app", choices=sorted(APPS))
    parser.add_argument("--flavor", choices=("dev", "prod"))
    parser.add_argument("--work", default=os.path.join(os.environ.get("RUNNER_TEMP", "/tmp"), "ios-signing"))
    parser.add_argument("--ipa-dir")
    args = parser.parse_args(argv)
    env, work = os.environ, pathlib.Path(args.work)

    if args.command == "cleanup":
        cleanup(work, args.app)
        return 0
    if args.command == "secrets":
        missing = missing_secrets(env)
        output("configured", "false" if missing else "true")
        if missing:
            summary(f"**not published: secrets missing** ({', '.join(missing)}). "
                    "See docs/mobile/IOS_OWNER_ACTIONS.md.")
        return 0
    try:
        missing = missing_secrets(env)
        if args.command == "upload":
            upload(env, args.ipa_dir)
            return 0
        if missing:
            raise SigningError(f"missing secrets: {', '.join(missing)}")
        work.mkdir(parents=True, exist_ok=True, mode=0o700)
        dist_key = write_private(work / "dist.key", decode_secret(env, "IOS_DIST_PRIVATE_KEY_BASE64"))
        asc_key = write_private(work / "asc.p8", decode_secret(env, "ASC_KEY_P8_BASE64"))
        client = Client(lambda: make_jwt(asc_key, env["ASC_KEY_ID"], env["ASC_ISSUER_ID"]))
        if args.command == "install":
            install(client, dist_key, work, args.app, args.flavor, env["APPLE_TEAM_ID"])
            return 0
        try:
            ready, without_record = prepare(client, dist_key, json.loads(args.apps), args.flavor)
        finally:
            shutil.rmtree(work, ignore_errors=True)
        output("apps", json.dumps(ready))
        if without_record:
            wanted = ", ".join(bundle_id(a, args.flavor) for a in without_record)
            raise SigningError(f"not published: no App Store Connect app record for {wanted}. Records cannot be "
                               "created through the API; create them as in docs/mobile/IOS_OWNER_ACTIONS.md "
                               "(the bundle ids are now registered) and run the workflow again.")
        return 0
    except SigningError as error:
        print(f"::error::{error}")
        summary(f"**Failed:** {error}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
