"""Splash and offline state of a signed-in app on DEV (V3.1 frames CL-HS-024/049, PR-HS-001/086, BZ-HS-001).

Read-only: only the emulator's network is switched off, and it is switched back on afterwards.
The shots show whatever the app draws; judging them against the frames is the reviewer's job.
"""
import time

NETWORK = ("wifi", "data")


def _network(ui, state):
    for radio in NETWORK:
        ui["adb"]("shell", "svc", radio, state)


def splash_and_offline(ui, package, number, shot):
    try:
        _network(ui, "disable")
        time.sleep(3)
        ui["restart"](package)
        # capture_png directly: `shot` waits two seconds first and the splash is gone by then.
        ui["capture_png"](ui["splash_output"])
        time.sleep(15)
        shot("offline")
    finally:
        _network(ui, "enable")


STEPS = {f"{role}-offline": (role, splash_and_offline, False) for role in ("client", "business", "pro")}
