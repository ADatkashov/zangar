"""Splash and offline state of a signed-in app on DEV (V3.1 frames CL-HS-024/049, PR-HS-001/086, BZ-HS-001).

Read-only: only the emulator's network is switched off, and it is switched back on afterwards.
The shots show whatever the app draws; judging them against the frames is the reviewer's job.
"""
import time

NETWORK = ("wifi", "data")
SPLASH_FRAMES = 6
RECORDING = "/sdcard/zangar-splash.mp4"


def _network(ui, state):
    for radio in NETWORK:
        ui["adb"]("shell", "svc", radio, state)


def splash_and_offline(ui, package, number, shot):
    try:
        _network(ui, "disable")
        time.sleep(3)
        ui["adb"]("shell", "am", "force-stop", package)
        # A cleared task has no saved snapshot: without this Android first shows the last screen (run 53174239047).
        # Android 13+ leaves the icon off the splash of a launch from the shell unless asked to show it.
        first = ui["splash_output"]
        # The app's own splash is on screen for a fraction of a second, between screencaps: record the launch too.
        ui["adb"]("shell", f"screenrecord --time-limit 12 {RECORDING} >/dev/null 2>&1 &")
        ui["adb"]("shell", "am", "start", "--splashscreen-show-icon",
                  "-n", f"{package}/.MainActivity", "--activity-clear-task")
        # capture_png directly: `shot` waits two seconds first and the splash is gone by then. Several frames,
        # because the emulator's start time varies.
        for frame in range(1, SPLASH_FRAMES + 1):
            ui["capture_png"](first.with_name(f"{first.stem}-{frame}{first.suffix}"))
        time.sleep(15)
        ui["adb"]("pull", RECORDING, str(first.with_suffix(".mp4")))
        shot("offline")
        # The launcher's app list, for the app icon. «capture_png» again: the file is not an app screen.
        ui["adb"]("shell", "input", "keyevent", "KEYCODE_HOME")
        time.sleep(3)
        ui["adb"]("shell", "input", "swipe", "540", "2185", "540", "500", "300")
        time.sleep(3)
        ui["capture_png"](first.with_name(f"{first.stem}-launcher{first.suffix}"))
    finally:
        _network(ui, "enable")


STEPS = {f"{role}-offline": (role, splash_and_offline, False) for role in ("client", "business", "pro")}
