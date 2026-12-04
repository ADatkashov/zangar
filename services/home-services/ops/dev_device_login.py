"""Device check helper (DEV only). The DEV SMS provider is a FAKE: no SMS reaches a phone and the test code is readable only through the
admin-protected test endpoint. This script waits for a code sent to ONE fixed SYNTHETIC test number (not a real person's number) and prints it,
so the owner can sign in on a phone: enter the number in the app, the code appears in the run summary within seconds.
It creates/deletes nothing: the account for this number is created by the normal sign-up on first login. Prints only the synthetic number and
one-time codes of the fake provider. Env as in dev_smoke.py. WINDOW_MINUTES (default 15) bounds the wait."""
import json, os, re, sys, time, urllib.parse
sys.path.insert(0, os.path.dirname(__file__))
import dev_smoke as sm  # noqa: E402

kc, ds = sm.kc, sm.ds
PHONE = "+77019990001"   # synthetic test number, reserved for the device check


def last_code():
    s, b, _h = kc.http("GET", f"{kc.BASE}/zangar-test-sms/last?phone={urllib.parse.quote(PHONE)}", headers={"Authorization": "Bearer " + kc.admin_token()})
    m = re.search(r"(\d{6})", json.loads(b)["text"]) if s == 200 else None
    return m.group(1) if m else None


if __name__ == "__main__":
    ds._install_header_and_tolerant_admin()
    window = float(os.environ.get("WINDOW_MINUTES", "15"))
    seen = last_code()
    print(f"DEVICE_LOGIN number={PHONE} window_minutes={window}: enter this number in the app now", flush=True)
    deadline = time.time() + window * 60
    shown = 0
    while time.time() < deadline:
        c = last_code()
        if c and c != seen:
            seen = c; shown += 1
            print(f"DEVICE_LOGIN code={c}", flush=True)
        time.sleep(1.5)
    print(f"DEVICE_LOGIN done codes_shown={shown}", flush=True)
