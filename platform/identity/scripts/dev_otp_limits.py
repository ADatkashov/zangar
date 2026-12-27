"""DEV ONLY: phone-OTP send limits of the existing browser flows, updated IN PLACE (authenticator config only).

  dev_otp_limits.py base                              write the declared base limits and remove any elevation
  dev_otp_limits.py elevate --limit 20 --minutes 60   temporary higher limit for controlled DEV tests

The base limit is 5 SMS per phone per hour (environments/dev.json, never more). An elevation is honoured by the SPI only with
ZANGAR_ENV dev/local, only for synthetic numbers +7701999xxxx, and only until its expiry (at most 2 hours ahead): it ends by itself,
`base` merely ends it earlier. Why in place: kc_realm.py refuses to rebuild a bound flow. Creates/deletes no flow or step and never
touches the role gate. There is no environment option: the realm is the declared DEV realm. Prints no secrets."""
import argparse
import os
import sys
import time
import urllib.parse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kc_realm as kr  # noqa: E402

KEYS = ("otp.rate.phone.hour", "otp.rate.ip.hour")
MAX_ELEVATED_LIMIT = 50


def wanted(mode, limit, minutes, actor, now):
    """key -> value to set, None = remove the key (the SPI default applies again)."""
    want = {k: kr.OTP_CONFIG.get(k) for k in KEYS}
    want.update(dict.fromkeys(kr.ELEVATION_KEYS))
    if mode == "elevate":
        if not kr.MAX_SMS_PER_PHONE_HOUR < limit <= MAX_ELEVATED_LIMIT:
            raise SystemExit(f"--limit must be {kr.MAX_SMS_PER_PHONE_HOUR + 1}..{MAX_ELEVATED_LIMIT}")
        if not 1 <= minutes <= kr.MAX_ELEVATION_SECONDS // 60:
            raise SystemExit(f"--minutes must be 1..{kr.MAX_ELEVATION_SECONDS // 60}")
        want.update({"otp.elevated.phone.hour": str(limit), "otp.elevated.until": str(int(now) + minutes * 60),
                     "otp.elevated.by": actor})
    return want


def apply(admin, realm, clients, want):
    """Returns (number of phone-OTP steps found, number updated)."""
    R = f"/admin/realms/{realm}"
    found = changed = 0
    for c in clients:
        spec = kr.flow_spec(c)
        if spec is None:
            continue
        alias = spec[0]
        for e in admin.get(f"{R}/authentication/flows/{urllib.parse.quote(alias)}/executions"):
            if e.get("providerId") != "zangar-phone-otp" or not e.get("authenticationConfig"):
                continue
            found += 1
            cfg = admin.get(f"{R}/authentication/config/{e['authenticationConfig']}")
            have = {k: cfg["config"].get(k) for k in want}
            if have == want:
                print(f"{alias}: already set")
                continue
            for k, v in want.items():
                if v is None:
                    cfg["config"].pop(k, None)
                else:
                    cfg["config"][k] = v
            admin.write("PUT", f"{R}/authentication/config/{cfg['id']}", cfg, f"set {want} on {alias} (was {have})")
            changed += 1
    return found, changed


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("mode", choices=["base", "elevate"])
    ap.add_argument("--limit", type=int, default=20)
    ap.add_argument("--minutes", type=int, default=60)
    args = ap.parse_args(argv)
    realm_doc, clients = kr.desired_state("dev")
    actor = f"{os.environ.get('GITHUB_ACTOR', 'local')}/run-{os.environ.get('GITHUB_RUN_ID', '0')}"
    want = wanted(args.mode, args.limit, args.minutes, actor, time.time())
    found, changed = apply(kr.Admin(os.environ["KC_URL"], dry=False), realm_doc["realm"], clients, want)
    if not found:
        raise SystemExit("no phone-OTP step found: nothing was changed")
    line = f"OTP limits ({args.mode}) on {realm_doc['realm']}: {changed} of {found} step(s) updated by {actor}"
    if args.mode == "elevate":
        line += (f"; {args.limit} SMS/h for synthetic numbers until "
                 f"{time.strftime('%Y-%m-%d %H:%M UTC', time.gmtime(int(want['otp.elevated.until'])))}")
    print(line)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write(line + "\n")


if __name__ == "__main__":
    main()
