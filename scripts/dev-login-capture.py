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
CODE_FIELD = {"SMS code", "Код из SMS", "SMS-тегі код"}
PHONE_ERRORS = {
    "Too many requests. Try again later.",
    "No connection to the server. Check the internet and try again.",
    "Не удалось отправить SMS. Повторите позже.",
    "Нет связи с сервером. Проверьте интернет и повторите.",
}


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


def editable(tree):
    return next((node for node in tree if node.get("class") == "android.widget.EditText"), None)


def form(tree, button_labels):
    field = editable(tree)
    button = labelled(tree, button_labels)
    return (field, button) if field is not None and button is not None else None


def phone_is_entered(tree, expected):
    field = editable(tree)
    if field is None:
        return False
    return re.sub(r"\D", "", field.get("text", "")) == expected.removeprefix("+")


def code_field(tree):
    if labelled(tree, PHONE_ERRORS) is not None:
        raise RuntimeError("DEV sign-in reported a phone request error")
    sent_to = ("Code sent to ", "Код отправлен на ", "Код +7")
    if (
        labelled(tree, CODE_FIELD) is not None
        or form(tree, SIGN_IN) is not None
        or any(
            any(label.startswith(sent_to) for label in node.get(attribute, "").splitlines())
            for node in tree
            for attribute in ("text", "content-desc")
        )
    ):
        return editable(tree)
    return None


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


def hide_keyboard():
    ime = adb("shell", "dumpsys", "input_method")
    if b"mInputShown=true" in ime or b"mIsInputViewShown=true" in ime:
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(1)


def capture_png(output):
    screenshot = adb("exec-out", "screencap", "-p")
    if not screenshot.startswith(b"\x89PNG\r\n\x1a\n"):
        raise RuntimeError("Emulator did not return a PNG")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(screenshot)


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
        time.sleep(1)
        phone = FIXTURE_NUMBERS[role]
        enter(phone)
        wait_for(package, lambda tree: phone_is_entered(tree, phone), "phone input", 30)
        # The phone field handles keyboard submission too. Prefer it while focused.
        adb("shell", "input", "keyevent", "KEYCODE_ENTER")
        time.sleep(2)
        if form(nodes(package), GET_CODE) is not None:
            hide_keyboard()
            _, submit = wait_for(package, lambda tree: form(tree, GET_CODE), "phone submit")
            tap(submit)
        print("Phone request submitted", flush=True)

        try:
            wait_for(package, code_field, "SMS field", 160)
            hide_keyboard()
            field, submit = wait_for(package, lambda tree: form(tree, SIGN_IN), "SMS submit")
        except RuntimeError:
            # No OTP has been entered at this point; capture the synthetic phone flow only.
            capture_png(Path("dev-login-diagnostics") / f"{role}-before-code-entry.png")
            raise
        tap(field)
        time.sleep(1)
        enter(otp)
        hide_keyboard()
        tap(submit)
        print("SMS challenge submitted", flush=True)
        wait_for(package, lambda tree: signed_in(tree, role), "signed-in navigation", 220)

        capture_png(output)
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
