"""One-off purge of smoke users that accumulated BEFORE per-run cleanup existed. Dry run unless APPLY=1.
A user is deleted only if ALL hold: its phone matches the reserved test pattern +7701XXXXXXX, it holds no privileged role, it has no
email/first/last name, and it was CREATED inside the time window of a recorded GitHub Actions run of a smoke workflow
(WINDOWS = JSON list of [start_ms, end_ms] taken from the Actions API). Everything else is left untouched and reported."""
import json, os, re, sys
import kc
from test_dev_smoke import _install_header_and_tolerant_admin

PATTERN = re.compile(r"^\+7701\d{7}$")


def in_windows(ts, windows):
    return any(a - 60_000 <= ts <= b + 60_000 for a, b in windows)


def main():
    _install_header_and_tolerant_admin()
    windows = json.loads(os.environ["WINDOWS"])
    apply = os.environ.get("APPLY") == "1"
    users, first = [], 0
    while True:
        s, b = kc.adm("GET", f"/users?first={first}&max=100&briefRepresentation=false")
        assert s == 200, s
        users += b
        if len(b) < 100:
            break
        first += 100
    keep, drop = [], []
    for u in users:
        phones = (u.get("attributes") or {}).get("phone_number", [])
        roles = {r["name"] for r in kc.adm("GET", f"/users/{u['id']}/role-mappings/realm")[1] or []}
        test_like = (len(phones) == 1 and PATTERN.match(phones[0]) and not (roles & kc.PRIVILEGED_ROLES)
                     and not (u.get("email") or u.get("firstName") or u.get("lastName")) and in_windows(u["createdTimestamp"], windows))
        (drop if test_like else keep).append(u)
    print(f"LEGACY users={len(users)} provable_test_users={len(drop)} kept={len(keep)} apply={apply}")
    if apply:
        for u in drop:
            kc.adm("DELETE", f"/users/{u['id']}")
        s, b = kc.adm("GET", "/users/count")
        print(f"LEGACY deleted={len(drop)} remaining={b}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
