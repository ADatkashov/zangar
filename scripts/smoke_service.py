"""Smoke-test an independently built service artifact over HTTP."""
import argparse
import json
import os
from pathlib import Path
import selectors
import subprocess
from urllib.error import HTTPError
from urllib.request import Request, urlopen


def smoke(service, jar):
    with subprocess.Popen(
        ["java", "-jar", str(jar)],
        env={**os.environ, "PORT": "0"},
        stdout=subprocess.PIPE,
        text=True,
    ) as process:
        try:
            with selectors.DefaultSelector() as selector:
                selector.register(process.stdout, selectors.EVENT_READ)
                if not selector.select(timeout=10):
                    raise RuntimeError(f"{service} did not start within 10 seconds")
                port = int(process.stdout.readline())
            base_url = f"http://127.0.0.1:{port}"
            with urlopen(f"{base_url}/healthz", timeout=5) as response:
                body = json.load(response)
                if body != {"service": service, "status": "ok"}:
                    raise RuntimeError(f"Unexpected health response: {body}")
            for path, method, expected_status in [
                ("/healthz/unknown", "GET", 404),
                ("/healthz", "POST", 405),
            ]:
                try:
                    with urlopen(Request(base_url + path, method=method), timeout=5):
                        raise RuntimeError(f"Expected HTTP {expected_status} for {method} {path}")
                except HTTPError as error:
                    with error:
                        if error.code != expected_status:
                            raise
        finally:
            process.kill()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("service")
    parser.add_argument("jar", type=Path)
    args = parser.parse_args()
    smoke(args.service, args.jar)
    print(f"{args.service}: HTTP smoke passed")
