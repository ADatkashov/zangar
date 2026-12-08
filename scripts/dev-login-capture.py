"""Capture the signed-in landing screen in an Android emulator using a DEV fixture."""
import argparse
import os
import re
import subprocess
import time
from pathlib import Path
from xml.etree import ElementTree

FIXTURE_NUMBERS = {
    "client": "+77019990001",
    "business": "+77019990002",
    "pro": "+77019990003",
    "control": "+77019990004",
}
HOME_LABELS = {
    "client": {"Home", "Главная", "Басты"},
    "business": {"Overview", "Обзор", "Шолу", "Requests", "Заявки", "Өтінімдер"},
    "pro": {"Jobs", "Задания", "Тапсырмалар"},
    "control": {"Overview", "Обзор", "Шолу", "Orders", "Заказы", "Тапсырыстар"},
}
PROFILE = {"Profile", "Профиль"}
GET_CODE = {"Get code", "Получить код", "Код алу"}
SIGN_IN = {"Sign in", "Войти", "Кіру"}


def adb(*args, payload=None, timeout=30):
    result = subprocess.run(
        ["adb", *args], input=payload, capture_output=True, timeout=timeout, check=False
    )
    if result.returncode:
        raise RuntimeError("Android emulator command failed")
    return result.stdout


def nodes(package):
    path = "/data/local/tmp/zangar-device-ui.xml"
    try:
        adb("shell", "uiautomator", "dump", path)
        contents = adb("exec-out", "cat", path)
        root = ElementTree.fromstring(contents)
        return [node for node in root.iter("node") if node.get("package") == package]
    except (RuntimeError, ElementTree.ParseError, subprocess.TimeoutExpired):
        return []
    finally:
        adb("shell", "rm", "-f", path)


def labelled(tree, labels):
    return next(
        (
            node
            for node in tree
            if any(
                label in labels
                for attribute in ("text", "content-desc")
                for label in node.get(attribute, "").splitlines()
            )
        ),
        None,
    )


def form(tree, button_labels):
    field = next((node for node in tree if node.get("class") == "android.widget.EditText"), None)
    button = labelled(tree, button_labels)
    return (field, button) if field is not None and button is not None else None


def wait_for(package, match, description, seconds=100):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        value = match(nodes(package))
        if value:
            return value
        time.sleep(2)
    raise RuntimeError(f"Timed out waiting for {description}")


def tap(node):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))


def enter(text):
    # Both callers pass only validated digits and an optional leading plus.
    adb("shell", "sh", "-s", payload=f"input text {text}\n".encode())


def signed_in(tree, role):
    return (
        labelled(tree, HOME_LABELS[role]) is not None
        and labelled(tree, PROFILE) is not None
        and labelled(tree, GET_CODE | SIGN_IN) is None
    )


def capture(role, apk, output):
    otp = os.environ.pop("DEV_TEST_LOGIN_CODE", "")
    if not re.fullmatch(r"[0-9]{6}", otp):
        raise RuntimeError("Configure DEV_TEST_LOGIN_CODE on the protected dev environment")

    package = f"kz.zangar.zangar_{role}"
    adb("wait-for-device")
    adb("install", "-r", str(apk), timeout=120)
    adb("shell", "pm", "clear", package)
    adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
    try:
        field, _ = wait_for(package, lambda tree: form(tree, GET_CODE), "phone form")
        tap(field)
        enter(FIXTURE_NUMBERS[role])
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        _, submit = wait_for(package, lambda tree: form(tree, GET_CODE), "phone submit")
        tap(submit)

        field, submit = wait_for(package, lambda tree: form(tree, SIGN_IN), "SMS form", 220)
        tap(field)
        enter(otp)
        tap(submit)
        wait_for(package, lambda tree: signed_in(tree, role), "signed-in navigation", 220)

        screenshot = adb("exec-out", "screencap", "-p")
        if not screenshot.startswith(b"\x89PNG\r\n\x1a\n"):
            raise RuntimeError("Emulator did not return a PNG")
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_bytes(screenshot)
    finally:
        adb("shell", "pm", "clear", package)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("role", choices=FIXTURE_NUMBERS)
    parser.add_argument("apk", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    try:
        capture(args.role, args.apk, args.output)
    except RuntimeError as error:
        raise SystemExit(str(error)) from None
    except (ValueError, subprocess.TimeoutExpired):
        # A subprocess error can hold command details. Never print it.
        raise SystemExit("Could not complete Android device capture") from None
