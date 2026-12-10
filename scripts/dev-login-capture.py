"""Capture the signed-in landing screen in an Android emulator using a DEV fixture."""
import argparse
import os
import re
import subprocess
import time
from io import BytesIO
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


def wait_for(package, match, description, seconds=100):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        value = match(nodes(package))
        if value is not None and (isinstance(value, ElementTree.Element) or value):
            return value
        time.sleep(2)
    raise RuntimeError(f"Timed out waiting for {description}")


def tap(node):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))


def enter(text):
    # Callers pass validated phone or OTP digits, or a fixed ASCII search word.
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


def challenge_button(png):
    """Find the primary CTA only on the verified pre-OTP screen."""
    from PIL import Image

    ocr = subprocess.run(
        ["tesseract", "stdin", "stdout", "--psm", "11"],
        input=png, capture_output=True, timeout=15, check=False,
    )
    if ocr.returncode or b"code sent to" not in ocr.stdout.lower():
        return None
    with Image.open(BytesIO(png)) as original:
        screen = original.convert("RGB")
        width, height = screen.size
        # The shared light palette uses the indigo primary on the full-width submit button.
        samples = [int(width * x / 10) for x in (2, 3, 4, 6, 7, 8)]
        rows = [
            y for y in range(height // 6, height * 4 // 5)
            if sum(screen.getpixel((x, y)) == (55, 48, 163) for x in samples) >= 5
        ]
        bands = []
        for y in rows:
            if bands and y - bands[-1][1] <= height // 100:
                bands[-1] = (bands[-1][0], y)
            else:
                bands.append((y, y))
        for top, bottom in bands:
            if height // 40 <= bottom - top < height // 8:
                return width // 2, (top + bottom) // 2
    return None


def wait_for_challenge():
    deadline = time.monotonic() + 160
    while time.monotonic() < deadline:
        point = challenge_button(adb("exec-out", "screencap", "-p"))
        if point is not None:
            return point
        time.sleep(3)
    raise RuntimeError("Timed out waiting for the visible SMS challenge")


def signed_in(tree, role):
    return (
        labelled(tree, HOME_LABELS[role]) is not None
        and labelled(tree, PROFILE) is not None
        and labelled(tree, GET_CODE | SIGN_IN) is None
    )


def favorite_control(tree, checked=None):
    control = next(
        (
            node for node in tree
            if node.get("content-desc") == "Избранное"
            and node.get("checkable") == "true"
        ),
        None,
    )
    if control is not None and (checked is None or control.get("checked") == checked):
        return (control,)
    return None


def verify_client_favorites(package):
    """Verify DEV writes by reloading Home in a fresh app process."""
    def reload_home():
        adb("shell", "am", "force-stop", package)
        adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
        return wait_for(package, favorite_control, "Client Home favorite control", 90)[0]

    original = reload_home()
    initial = original.get("checked")
    updated = "false" if initial == "true" else "true"
    try:
        tap(original)
        wait_for(package, lambda tree: favorite_control(tree, updated), "favorite toggle")
        time.sleep(3)
        if reload_home().get("checked") != updated:
            raise RuntimeError("DEV favorite state did not persist after restart")
    finally:
        current = reload_home()
        if current.get("checked") != initial:
            tap(current)
            wait_for(package, lambda tree: favorite_control(tree, initial), "favorite restoration")
            time.sleep(3)
            if reload_home().get("checked") != initial:
                raise RuntimeError("DEV favorite restoration did not persist after restart")
    print("DEV Client favorite toggle and restoration persisted after restart", flush=True)


CATALOG_CATEGORIES = ("Сантехника", "Электрика", "Ремонт", "Уборка", "Климат", "Сборка мебели")
CATALOG_SLUGS = ("plumbing", "electrical", "repair", "cleaning", "climate", "furniture")


CHIP_ROW = {}  # y of the chip row, taken while the "Все" chip is still on screen


def swipe_chips(tree, direction):
    """Scroll the horizontal category chip row (the row keeps the height it had when "Все" was visible)."""
    anchor = labelled(tree, {"Все"})
    if anchor is not None:
        _x1, y1, _x2, y2 = map(int, re.findall(r"\d+", anchor.get("bounds", "")))
        CHIP_ROW["y"] = (y1 + y2) // 2
    y = CHIP_ROW.get("y")
    if y is None:
        return
    start, end = (950, 150) if direction == "left" else (150, 950)
    adb("shell", "input", "swipe", str(start), str(y), str(end), str(y), "300")
    time.sleep(1)


def chip(package, name):
    """The category chip [name]: scroll the chip row back to its start first, then forward until the chip is on screen."""
    for attempt in range(10):
        tree = nodes(package)
        node = labelled(tree, {name})
        if node is not None:
            return node
        swipe_chips(tree, "right" if attempt < 3 else "left")
    raise RuntimeError(f"Timed out waiting for the {name} chip")


def category_services_shown(package, name):
    def shown(tree):
        title = containing(tree, f"Услуги в категории «{name}»")
        return title if title is not None and editable(tree) is not None else None

    return wait_for(package, shown, f"{name} service list", 120)


def capture_client_catalog(package, output):
    """The universal catalog: chips -> concrete services per category, search results, details and back with the state kept."""
    tap(wait_for(package, lambda tree: labelled(tree, {"Услуги"}), "Services tab"))
    wait_for(package, lambda tree: labelled(tree, {"Сантехника"}) if editable(tree) is not None else None, "loaded Services catalog", 160)
    swipe_chips(nodes(package), "right")  # remembers the chip row height while "Все" is visible
    time.sleep(4)
    capture_png(output.with_name(output.stem + "-all" + output.suffix))
    for index, (name, slug) in enumerate(zip(CATALOG_CATEGORIES, CATALOG_SLUGS), start=1):
        tap(chip(package, name))
        category_services_shown(package, name)
        time.sleep(6)  # the cover photos come from storage
        capture_png(output.with_name(f"{output.stem}-{index}-{slug}{output.suffix}"))
    # Search over services: the same universal catalog in its results mode.
    tap(chip(package, "Все"))
    time.sleep(2)
    tap(wait_for(package, editable, "catalog search field"))
    enter("faucet")  # ASCII only through adb: matches the English titles of the seeded services
    hide_keyboard()
    wait_for(package, lambda tree: containing(tree, "Найдено"), "search results", 60)
    time.sleep(4)
    capture_png(output.with_name(output.stem + "-search" + output.suffix))
    clear = wait_for(package, lambda tree: labelled(tree, {"Очистить поиск"}), "clear catalog search")
    tap(clear)
    hide_keyboard()
    # Plumbing -> faucet service -> details -> back keeps the category.
    tap(chip(package, "Сантехника"))
    category_services_shown(package, "Сантехника")
    card = wait_for(package, lambda tree: containing(tree, "Установка смесителя"), "faucet service card", 60)
    tap(card)
    wait_for(package, lambda tree: labelled(tree, {"Заказать услугу"}), "service details from the catalog", 120)
    time.sleep(8)
    capture_png(output.with_name(output.stem + "-details" + output.suffix))
    adb("shell", "input", "swipe", "900", "500", "200", "500", "300")  # next gallery photo
    time.sleep(3)
    capture_png(output.with_name(output.stem + "-details-photo2" + output.suffix))
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    category_services_shown(package, "Сантехника")
    time.sleep(3)
    capture_png(output.with_name(output.stem + "-back-kept-category" + output.suffix))
    adb("shell", "cmd", "uimode", "night", "yes")
    category_services_shown(package, "Сантехника")
    time.sleep(5)
    capture_png(output.with_name(output.stem + "-dark-1-plumbing" + output.suffix))
    tap(chip(package, "Электрика"))
    category_services_shown(package, "Электрика")
    time.sleep(5)
    capture_png(output.with_name(output.stem + "-dark-2-electrical" + output.suffix))
    print("Services catalog: categories, search, details and back passed", flush=True)


def containing(tree, fragment):
    """First node whose text or content description contains [fragment] (cards describe themselves with title and price)."""
    return next(
        (node for node in tree if any(fragment in node.get(attribute, "") for attribute in ("text", "content-desc"))),
        None,
    )


def capture_client_details(package, output):
    """Open the seeded faucet service from Home, check the real details screen and capture it in light and dark."""
    card = wait_for(package, lambda tree: containing(tree, "Установка смесителя"), "faucet service card", 120)
    tap(card)

    def opened(tree):
        return labelled(tree, {"Заказать услугу"}) is not None and labelled(tree, {"Что входит"}) is not None

    wait_for(package, opened, "service details screen", 120)
    time.sleep(8)  # the gallery photos come from storage: let the first one load before the picture
    capture_png(output)
    # The lower part: the included works and the recommended master.
    adb("shell", "input", "swipe", "540", "1700", "540", "700", "400")
    wait_for(package, lambda tree: containing(tree, "Алмат С.") is not None, "recommended master", 60)
    time.sleep(2)
    capture_png(output.with_name(output.stem + "-scrolled" + output.suffix))
    adb("shell", "cmd", "uimode", "night", "yes")
    wait_for(package, opened, "dark service details screen", 60)
    time.sleep(5)
    capture_png(output.with_name(output.stem + "-scrolled-dark" + output.suffix))
    adb("shell", "input", "swipe", "540", "700", "540", "1700", "400")
    time.sleep(2)
    capture_png(output.with_name(output.stem + "-dark" + output.suffix))
    print("Service details screen opened and captured", flush=True)


def capture(role, apk, output, verify_favorites=False, verify_catalog=False, verify_details=False):
    otp = os.environ.pop("DEV_TEST_LOGIN_CODE", "")
    if not re.fullmatch(r"[0-9]{6}", otp):
        raise RuntimeError("Configure DEV_TEST_LOGIN_CODE on the protected dev environment")

    package = f"kz.zangar.zangar_{role}"
    adb("wait-for-device")
    adb("install", "-r", str(apk), timeout=120)
    adb("shell", "pm", "clear", package)
    adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
    code_labels = GET_CODE | {"Continue", "Продолжить", "Жалғастыру"} if role == "business" else GET_CODE
    try:
        field, _ = wait_for(package, lambda tree: form(tree, code_labels), "phone form")
        tap(field)
        time.sleep(1)
        phone = FIXTURE_NUMBERS[role]
        enter(phone)
        wait_for(package, lambda tree: phone_is_entered(tree, phone), "phone input", 30)
        # The phone field handles keyboard submission too. Prefer it while focused.
        adb("shell", "input", "keyevent", "KEYCODE_ENTER")
        time.sleep(2)
        if form(nodes(package), code_labels) is not None:
            hide_keyboard()
            _, submit = wait_for(package, lambda tree: form(tree, code_labels), "phone submit")
            tap(submit)
        print("Phone request submitted", flush=True)

        try:
            if role == "business":
                titles = {"Confirm your number", "Подтвердите номер", "Нөмірді растаңыз"}
                field = wait_for(package, lambda tree: editable(tree) if labelled(tree, titles) is not None else None,
                                 "Business OTP form")
                tap(field)
            else:
                submit_x, submit_y = wait_for_challenge()
        except RuntimeError:
            # No OTP has been entered here.
            capture_png(Path("dev-login-diagnostics") / f"{role}-before-code-entry.png")
            raise
        # Both OTP implementations autofocus the field. Never capture screen pixels while the OTP is visible.
        enter(otp)
        if role == "business":
            adb("shell", "input", "keyevent", "KEYCODE_ENTER")
        else:
            adb("shell", "input", "tap", str(submit_x), str(submit_y))
        print("SMS challenge submitted", flush=True)
        wait_for(package, lambda tree: signed_in(tree, role), "signed-in navigation", 220)
        if role == "client":
            # The pre-OTP OCR expects English. Switch only after the signed-in screen is visible.
            adb("shell", "cmd", "locale", "set-app-locales", package, "--locales", "ru-RU")
            wait_for(
                package,
                lambda tree: labelled(tree, {"Главная"}) is not None and labelled(tree, {"Профиль"}) is not None,
                "Russian Client navigation",
            )

        if verify_catalog:
            adb("shell", "cmd", "uimode", "night", "no")
            capture_client_catalog(package, output.with_name(output.stem.replace("-home", "-catalog") + output.suffix))
            return

        if verify_details:
            adb("shell", "cmd", "uimode", "night", "no")
            time.sleep(10)  # Home loads its featured cards from the API
            capture_client_details(package, output.with_name(output.stem.replace("-home", "-details") + output.suffix))
            return

        time.sleep(10)  # the Home content comes from the API and the cover images from storage: let them load before the picture
        capture_png(output)
        # Same screen in the dark system theme (the app follows the system setting by default).
        adb("shell", "cmd", "uimode", "night", "yes")
        time.sleep(5)
        capture_png(output.with_name(output.stem + "-dark" + output.suffix))
        if role == "client" and verify_favorites:
            verify_client_favorites(package)
    finally:
        adb("shell", "cmd", "uimode", "night", "auto")
        adb("shell", "pm", "clear", package)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("role", choices=FIXTURE_NUMBERS)
    parser.add_argument("apk", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--verify-favorites", action="store_true")
    parser.add_argument("--verify-catalog", action="store_true")
    parser.add_argument("--verify-details", action="store_true")
    args = parser.parse_args()
    if args.verify_details and (args.role != "client" or args.verify_favorites or args.verify_catalog):
        parser.error("--verify-details requires the Client role and a separate capture")
    if args.verify_catalog and (args.role != "client" or args.verify_favorites):
        parser.error("--verify-catalog requires the Client role and a separate capture from favorites")
    try:
        capture(args.role, args.apk, args.output, verify_favorites=args.verify_favorites, verify_catalog=args.verify_catalog, verify_details=args.verify_details)
    except RuntimeError as error:
        raise SystemExit(str(error)) from None
    except (ValueError, subprocess.TimeoutExpired):
        # A subprocess error can hold command details. Never print it.
        raise SystemExit("Could not complete Android device capture") from None
