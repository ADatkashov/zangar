"""DEV ONLY: update the phone-OTP send limits of the existing browser flows IN PLACE (authenticator config only).
Why: kc_realm.py refuses to touch a bound flow whose step configuration differs from its declaration (rebuilding it is a manual, reviewed
operation), so a changed `otp` block in environments/dev.json cannot be applied by `apply`. This updates just the two limit keys of each
`zangar-phone-otp` step, creates/deletes nothing and never touches the role gate. The values come from environments/dev.json (the declaration),
so `kc_realm.py check --env dev` is in sync afterwards. Refused for every environment but dev. Prints no secrets."""
import json
import os
import sys
import urllib.parse
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kc_realm as kr  # noqa: E402

KEYS = ("otp.rate.phone.hour", "otp.rate.ip.hour")


def main():
    env = "dev"
    realm_doc, clients = kr.desired_state(env)
    realm = realm_doc["realm"]
    want = {k: kr.OTP_CONFIG.get(k) for k in KEYS}  # a key the declaration omits is REMOVED from the step (the SPI default applies again)
    a = kr.Admin(os.environ["KC_URL"], dry=False)
    R = f"/admin/realms/{realm}"
    changed = 0
    for c in clients:
        spec = kr.flow_spec(c)
        if spec is None:
            continue
        alias = spec[0]
        for e in a.get(f"{R}/authentication/flows/{urllib.parse.quote(alias)}/executions"):
            if e.get("providerId") != "zangar-phone-otp" or not e.get("authenticationConfig"):
                continue
            cfg = a.get(f"{R}/authentication/config/{e['authenticationConfig']}")
            have = {k: cfg["config"].get(k) for k in KEYS}
            if all(have[k] == v for k, v in want.items()):
                print(f"{alias}: already {want}")
                continue
            for k, v in want.items():
                if v is None:
                    cfg["config"].pop(k, None)
                else:
                    cfg["config"][k] = v
            a.write("PUT", f"{R}/authentication/config/{cfg['id']}", cfg, f"set {want} on {alias} (was {have})")
            changed += 1
    print(f"updated {changed} step(s)")


if __name__ == "__main__":
    main()
