"""Outside-in reliability check of the shared DEV services (.github/dev.env). Read-only GET requests, no sign-in.

    python3 -m scripts.reliability.dev_check

Per service: the first request (includes waking a sleeping Render Free instance), then warm requests, and the days
left on its TLS certificate. Exit code 1 if a service does not answer 200 or its certificate is about to expire.
With TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID set, a failure is also sent to Telegram. TELEGRAM_TEST=true sends only a
test message, to prove the delivery without waiting for a failure; exit code 1 if it was not sent.
"""
import http.client
import json
import os
import socket
import ssl
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

READINESS = "/actuator/health/readiness"
# name, environment variable, path. A variable that is empty or unset skips its service.
SERVICES = (
    ("identity", "IDENTITY_ISSUER", "/.well-known/openid-configuration"),
    ("feature-flags", "FEATURE_FLAGS_URL", READINESS),
    ("home-services", "HOME_SERVICES_URL", READINESS),
    ("beauty", "BEAUTY_URL", READINESS),
    ("control", "CONTROL_URL", "/"),
)
WAKE_TIMEOUT = 240
WARM_TIMEOUT = 15
WARM_REQUESTS = 5
SLOW_WARM_SECONDS = 2.0
MIN_CERT_DAYS = 14


def fetch(url, timeout):
    """(HTTP status or 0, seconds)."""
    started = time.monotonic()
    try:
        with urllib.request.urlopen(url, timeout=timeout) as response:
            response.read()
            status = response.status
    except urllib.error.HTTPError as error:
        status = error.code
    except (OSError, ValueError, http.client.HTTPException):
        status = 0
    return status, time.monotonic() - started


def cert_days(url):
    host = urllib.parse.urlsplit(url).hostname
    try:
        with socket.create_connection((host, 443), timeout=WARM_TIMEOUT) as raw:
            with ssl.create_default_context().wrap_socket(raw, server_hostname=host) as tls:
                return int((ssl.cert_time_to_seconds(tls.getpeercert()["notAfter"]) - time.time()) // 86400)
    except OSError:
        return None


def check(name, url, fetch=fetch, cert_days=cert_days):
    status, first = fetch(url, WAKE_TIMEOUT)
    warm = [fetch(url, WARM_TIMEOUT) for _ in range(WARM_REQUESTS)] if status == 200 else []
    failed = [s for s, _ in warm if s != 200]
    slowest = max((t for _, t in warm), default=None)
    days = cert_days(url)
    problems = []
    if status != 200:
        problems.append(f"first request: {status or 'no answer'}")
    if failed:
        problems.append(f"{len(failed)} of {WARM_REQUESTS} warm requests failed")
    if days is not None and days < MIN_CERT_DAYS:
        problems.append(f"certificate expires in {days} days")
    notes = [f"warm request over {SLOW_WARM_SECONDS:g} s"] if slowest and slowest > SLOW_WARM_SECONDS else []
    return {"name": name, "first": first, "slowest": slowest, "days": days, "problems": problems, "notes": notes}


def report(results):
    lines = ["| Service | First request, s | Slowest warm, s | Certificate, days | Result |", "|---|---|---|---|---|"]
    for r in results:
        warm = "—" if r["slowest"] is None else f"{r['slowest']:.2f}"
        days = "—" if r["days"] is None else str(r["days"])
        lines.append(f"| {r['name']} | {r['first']:.1f} | {warm} | {days} | "
                     f"{'; '.join(r['problems'] + r['notes']) or 'ok'} |")
    return "\n".join(lines) + "\n"


def send_telegram(text, env, send=urllib.request.urlopen):
    """True if the message was sent. The token is in the URL, so no error of this request is ever printed."""
    token, chat = env.get("TELEGRAM_BOT_TOKEN"), env.get("TELEGRAM_CHAT_ID")
    if not (token and chat):
        return False
    body = json.dumps({"chat_id": chat, "text": text}).encode()
    try:
        request = urllib.request.Request(f"https://api.telegram.org/bot{token}/sendMessage", body,
                                         {"Content-Type": "application/json"})
        with send(request, timeout=WARM_TIMEOUT):
            return True
    except Exception:  # noqa: BLE001 - see the docstring
        print("dev_check: the Telegram message was not sent", file=sys.stderr)
        return False


def notify(results, env, send=urllib.request.urlopen):
    broken = [f"{r['name']}: {'; '.join(r['problems'])}" for r in results if r["problems"]]
    return bool(broken) and send_telegram("\n".join(["ZANGAR DEV check failed", *broken]), env, send)


def test_delivery(env, send=urllib.request.urlopen):
    if send_telegram("ZANGAR DEV: test message, alert delivery works", env, send):
        print("dev_check: the test message was sent")
        return 0
    print("dev_check: no test message; check the TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID secrets and that the bot "
          "was started in that chat", file=sys.stderr)
    return 1


def main(env=os.environ):
    if env.get("TELEGRAM_TEST") == "true":
        return test_delivery(env)
    results = [check(name, env[variable].rstrip("/") + path) for name, variable, path in SERVICES if env.get(variable)]
    if not results:
        print("dev_check: no service URL is set", file=sys.stderr)
        return 1
    text = report(results)
    print(text)
    if env.get("GITHUB_STEP_SUMMARY"):
        with open(env["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
            summary.write("### DEV reliability check\n\n" + text)
    notify(results, env)
    return 1 if any(r["problems"] for r in results) else 0


if __name__ == "__main__":
    sys.exit(main())
