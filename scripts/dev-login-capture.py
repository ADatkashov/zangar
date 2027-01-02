"""Capture the signed-in landing screen in an Android emulator using a DEV fixture."""
import argparse
import contextlib
import os
import re
import subprocess
import sys
import time
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree

import dev_beauty_chain
import dev_business_captures_orders
import dev_business_captures_services
import dev_business_captures_team
import dev_control_tour
import dev_estimate_chain
import dev_pro_accounts
import dev_pro_finish
import dev_pro_order_states
import dev_offline
import dev_pro_job_tour
import dev_pro_time_off
import dev_pro_today
import dev_pro_tour
import dev_cross_app
import dev_dispute_chain
import dev_client_states
import dev_control_states

FIXTURE_NUMBERS = {
    "client": "+77019990001",
    "business": "+77019990002",
    "pro": "+77019990003",
    "control": "+77019990004",
}
HOME_LABELS = {
    "client": {"Home", "Главная", "Басты"},
    "business": {"Overview", "Обзор", "Шолу", "Requests", "Заявки", "Өтінімдер", "Home", "Главная", "Басты бет", "Orders", "Заказы", "Тапсырыстар"},
    "pro": {"Jobs", "Задания", "Тапсырмалар", "Сегодня", "Today", "Бүгін", "Заказы", "Orders", "Тапсырыстар", "Расписание", "Кесте", "Schedule"},
    # The phone Control root is "Today"; older APKs title it "Home"/"Overview".
    "control": {"Today", "Сегодня", "Бүгін", "Overview", "Обзор", "Шолу", "Orders", "Заказы", "Тапсырыстар"},
}
PROFILE = {"Profile", "Профиль"}
# The Business profile tab is the company hub: "Бизнес" from V3.1, "Профиль" in older builds.
BUSINESS_PROFILE = PROFILE | {"Business", "Бизнес"}
# Control has no Profile tab: its profile and settings live behind the "More" tab.
CONTROL_MORE = {"More", "Ещё", "Тағы"}
GET_CODE = {"Get code", "Получить код", "Код алу"}
SIGN_IN = {"Sign in", "Войти", "Кіру"}



# Emulator/adb transport failures (the command may never have reached the device).
ADB_TRANSPORT_ERRORS = ("error: closed", "device offline", "no devices/emulators found", "Unable to connect to adb daemon", "protocol fault")
# Only side-effect free commands are retried: a tap, swipe, key event or typed text may already have run.
ADB_IDEMPOTENT = (("shell", "uiautomator", "dump"), ("exec-out", "cat"), ("exec-out", "screencap"), ("shell", "rm"), ("shell", "dumpsys"))


def adb(*args, payload=None, timeout=30, attempts=3):
    idempotent = payload is None and any(tuple(args[: len(p)]) == p for p in ADB_IDEMPOTENT)
    for attempt in range(1, attempts + 1):
        result = subprocess.run(
            ["adb", *args], input=payload, capture_output=True, timeout=timeout, check=False
        )
        if not result.returncode:
            return result.stdout
        # Name the failing command (never stdin payloads: phone and code digits travel there) and the tool's own message.
        err = result.stderr.decode("utf-8", "replace").strip().replace("\n", " ")[:160]
        transport = any(m in err for m in ADB_TRANSPORT_ERRORS)
        if idempotent and transport and attempt < attempts:
            time.sleep(3 * attempt)
            continue
        raise RuntimeError(f"Android emulator command failed: adb {' '.join(args[:5])} -> {result.returncode} {err}")


DIAGNOSTICS_DIR = Path("dev-login-diagnostics")
# Log tags worth keeping for a failed sign-in: the Flutter engine/Dart print (the sign-in diagnostic line), the HTTP stacks, crashes.
LOGCAT_TAGS = ("flutter", "okhttp", "OkHttp", "chromium", "cronet", "System.err", "AndroidRuntime", "DartVM", "DEBUG", "libc", "NetworkSecurity")
_LOGCAT_TAG_LINE = re.compile(r"\s[VDIWEF]\s+(?:" + "|".join(re.escape(t) for t in LOGCAT_TAGS) + r")\s*:")
_LOGCAT_KEYED_VALUE = re.compile(r"(?i)\b(code|otp|token|secret|password|txn|verifier|challenge)(\W{1,4})[^\s,;)}\]]+")
_LOGCAT_DIGITS = re.compile(r"\d{4,}")


def redact_log_line(line):
    """A log line safe to store: values of code/otp/token-like keys and every run of 4 or more digits (OTP, phone, ids) are removed."""
    line = _LOGCAT_KEYED_VALUE.sub(lambda m: f"{m.group(1)}{m.group(2)}<redacted>", line)
    return _LOGCAT_DIGITS.sub("<n>", line)


def filter_logcat(text, package, limit=400):
    """Only lines from the app package or the networking/Flutter tags, redacted, newest `limit` lines."""
    kept = [
        redact_log_line(line.rstrip())
        for line in text.splitlines()
        if package in line or _LOGCAT_TAG_LINE.search(line)
    ]
    return kept[-limit:]


def ui_node_summary(limit=80):
    """What uiautomator sees (all packages), redacted: tells a missing node from a wrong label. Never raises."""
    path = "/data/local/tmp/zangar-device-ui-diag.xml"
    try:
        adb("shell", "uiautomator", "dump", path)
        root = ElementTree.fromstring(adb("exec-out", "cat", path))
        rows = [
            redact_log_line(" | ".join(
                (node.get("package", ""), node.get("class", ""), node.get("text", "")[:60].replace("\n", " "),
                 node.get("content-desc", "")[:60].replace("\n", " "), node.get("bounds", ""))
            ))
            for node in root.iter("node")
        ]
        return rows[:limit] or ["(no nodes)"]
    except Exception as error:
        return [f"ui dump unavailable: {type(error).__name__}"]
    finally:
        try:
            adb("shell", "rm", "-f", path)
        except Exception:
            pass


def dump_failure_diagnostics(role, package, error):
    """Write the exception text and a filtered logcat next to the diagnostic screenshots.
    Call only when the OTP was never typed: the workflow uploads this directory. Never raises."""
    try:
        DIAGNOSTICS_DIR.mkdir(parents=True, exist_ok=True)
        lines = [f"role={role} package={package}", f"exception={type(error).__name__}: {redact_log_line(str(error))[:500]}", ""]
        try:
            raw = adb("logcat", "-d", "-v", "threadtime", timeout=60, attempts=1).decode("utf-8", "replace")
            lines += filter_logcat(raw, package)
        except Exception as log_error:  # a dead emulator must not hide the real failure
            lines.append(f"logcat unavailable: {type(log_error).__name__}")
        lines += ["", "ui nodes (package | class | text | content-desc | bounds):"] + ui_node_summary()
        (DIAGNOSTICS_DIR / f"{role}-failure.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(f"Wrote {DIAGNOSTICS_DIR / (role + '-failure.txt')}", flush=True)
    except Exception as write_error:
        print(f"diagnostics skipped: {type(write_error).__name__}", flush=True)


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


def dismiss_notification_permission():
    """Decline an Android permission prompt (notifications after sign-in, location on a map); while it is up, the app's own
    nodes are not dumped."""
    path = "/data/local/tmp/zangar-device-ui.xml"
    try:
        adb("shell", "uiautomator", "dump", path)
        root = ElementTree.fromstring(adb("exec-out", "cat", path))
        for node in root.iter("node"):
            if node.get("resource-id", "").endswith(":id/permission_deny_button"):
                tap(node)
                print("Permission prompt declined", flush=True)
                return True
    except (RuntimeError, ElementTree.ParseError, subprocess.TimeoutExpired):
        pass
    return False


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
    # The shared phone field shows +7 as a prefix, so its text may hold only the national digits.
    digits = re.sub(r"\D", "", field.get("text", ""))
    full = expected.removeprefix("+")
    return digits in (full, full.removeprefix("7"))


# Set by a sweep that must end before the job timeout, so that the screenshots it took are still uploaded.
SWEEP_DEADLINE = None


def wait_for(package, match, description, seconds=100):
    if SWEEP_DEADLINE is not None and time.monotonic() > SWEEP_DEADLINE:
        raise RuntimeError(f"Out of time before {description}")
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        tree = nodes(package)
        value = match(tree)
        if value is not None and (isinstance(value, ElementTree.Element) or value):
            return value
        if not tree:
            dismiss_notification_permission()
        time.sleep(2)
    raise RuntimeError(f"Timed out waiting for {description}")


def tap(node):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))


def _bounds_point(bounds, fx, fy):
    """A point at fractions (fx, fy) of an accessibility bounds string like '[x1,y1][x2,y2]'."""
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", bounds or ""))
    return int(x1 + (x2 - x1) * fx), int(y1 + (y2 - y1) * fy)


def tap_at(node, fx, fy):
    x, y = _bounds_point(node.get("bounds", ""), fx, fy)
    adb("shell", "input", "tap", str(x), str(y))


def enter(text):
    # Callers pass validated phone or OTP digits, or a fixed ASCII search word.
    adb("shell", "sh", "-s", payload=f"input text {text}\n".encode())


def hide_keyboard():
    ime = adb("shell", "dumpsys", "input_method")
    if b"mInputShown=true" in ime or b"mIsInputViewShown=true" in ime:
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(1)


def screenshot(attempts=4):
    """A screenshot, retried: the software renderer occasionally drops its color buffer
    ("Failed to bind to texture") and a single hung screencap must not abort the capture."""
    for attempt in range(1, attempts + 1):
        try:
            png = adb("exec-out", "screencap", "-p", timeout=45)
        except (subprocess.TimeoutExpired, RuntimeError):
            png = b""
        if png.startswith(b"\x89PNG\r\n\x1a\n"):
            return png
        if attempt < attempts:
            time.sleep(5)
    raise RuntimeError("Emulator did not return a PNG after retries")


def capture_png(output):
    png = screenshot()
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(png)


def _primary_pixel(rgb):
    """The app primary: V3.1 #4C32BF and its gradient up to #6244C9, Design V2 #452DB6, legacy indigo #3730A3, Pro's emerald
    #047857, or the violet gradient (~#4808E5 to #6223FF)."""
    r, g, b = rgb[:3]
    v31 = 70 <= r <= 100 and 45 <= g <= 70 and 185 <= b <= 205
    return v31 or rgb[:3] in ((69, 45, 182), (55, 48, 163), (4, 120, 87)) or (60 <= r <= 125 and g <= 60 and b >= 215)


def challenge_button(png):
    """Find the primary CTA only on the verified pre-OTP screen."""
    from PIL import Image

    try:
        ocr = subprocess.run(
            ["tesseract", "stdin", "stdout", "--psm", "11"],
            input=png, capture_output=True, timeout=45, check=False,
        )
    except subprocess.TimeoutExpired:
        return None  # a slow runner must not abort the capture: wait_for_challenge polls again
    if ocr.returncode or b"code sent to" not in ocr.stdout.lower():
        return None
    with Image.open(BytesIO(png)) as original:
        screen = original.convert("RGB")
        width, height = screen.size
        # The submit button is the app primary: shared indigo #3730A3, or Pro's emerald #047857.
        samples = [int(width * x / 10) for x in (2, 3, 4, 6, 7, 8)]
        rows = [
            y for y in range(height // 6, height * 4 // 5)
            if sum(_primary_pixel(screen.getpixel((x, y))) for x in samples) >= 5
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
        return disabled_submit(screen)


def disabled_submit(screen):
    """The submit button before a code is typed: grey (#1608), so found by its word once the contrast is forced."""
    from PIL import Image

    plain = BytesIO()
    screen.convert("L").point(lambda value: 0 if value < 185 else 255).save(plain, "PNG")
    try:
        ocr = subprocess.run(["tesseract", "stdin", "stdout", "--psm", "11", "tsv"],
                             input=plain.getvalue(), capture_output=True, timeout=45, check=False)
    except subprocess.TimeoutExpired:
        return None
    for line in ocr.stdout.decode(errors="replace").splitlines()[1:]:
        cells = line.split("\t")
        if len(cells) == 12 and cells[11] in ("Continue", "Confirm"):
            left, top, wide, high = (int(cell) for cell in cells[6:10])
            if top > screen.size[1] // 3:  # the title may hold the word too; the button is lower
                return left + wide // 2, top + high // 2
    return None


def business_code_title(png):
    """True when OCR reads the title of Business's code screen. uiautomator times out on that screen (DEV runs
    53182008708 and 53184354643), so the tree alone never shows it. The code field is still empty here."""
    try:
        ocr = subprocess.run(
            ["tesseract", "stdin", "stdout", "--psm", "11"],
            input=png, capture_output=True, timeout=45, check=False,
        )
    except subprocess.TimeoutExpired:
        return False
    return not ocr.returncode and b"enter the code" in ocr.stdout.lower()


def wait_for_challenge():
    deadline = time.monotonic() + 160
    while time.monotonic() < deadline:
        point = challenge_button(screenshot())
        if point is not None:
            return point
        time.sleep(3)
    raise RuntimeError("Timed out waiting for the visible SMS challenge")


def signed_in(tree, role):
    if role == "pro" and labelled(tree, dev_pro_accounts.UNLINKED_TITLES) is not None:
        return True  # an account state without tabs
    if role == "client" and labelled(tree, dev_client_states.REGISTRATION) is not None:
        return True  # a client without a name gets the registration form over the tabs right after sign-in
    profile = BUSINESS_PROFILE if role == "business" else PROFILE | (CONTROL_MORE if role == "control" else set())
    return (
        labelled(tree, HOME_LABELS[role]) is not None
        and labelled(tree, profile) is not None
        and labelled(tree, GET_CODE | SIGN_IN) is None
    )


def sign_in_shape(tree, role):
    """What the screen is made of when sign-in never lands: yes/no facts and a count only, never text that could hold the code."""
    return {
        "nodes": len(tree),
        "home": labelled(tree, HOME_LABELS[role]) is not None,
        "profile": labelled(tree, PROFILE | (CONTROL_MORE if role == "control" else set())) is not None,
        "sign_in_button": labelled(tree, GET_CODE | SIGN_IN) is not None,
        "text_field": any("EditText" in node.get("class", "") for node in tree),
    }


def wait_for_signed_in(package, role):
    try:
        wait_for(package, lambda tree: signed_in(tree, role), "signed-in navigation", 220)
    except RuntimeError:
        print(f"Sign-in did not land: {sign_in_shape(nodes(package), role)}", flush=True)
        raise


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


def _any_text_startswith(tree, prefix):
    return next(
        (
            node
            for node in tree
            if any(
                value.startswith(prefix)
                for attribute in ("text", "content-desc")
                for value in (node.get(attribute, "") or "").splitlines()
            )
        ),
        None,
    )


# Segment chips of the Pro orders screen: the accessibility node reads "Все" and the count on separate lines.
PRO_ORDERS_MARKERS = {"Все", "All", "Барлығы", "Нет назначенных заказов", "No assigned jobs", "Тағайындалған тапсырыс жоқ"}


def pro_orders_ready(tree):
    """The Pro orders list is on screen: a segment chip or the empty state (older builds titled chips "Все · N")."""
    return (
        labelled(tree, PRO_ORDERS_MARKERS) is not None
        or _any_text_startswith(tree, "Все ") is not None
        or _any_text_startswith(tree, "All ") is not None
    )


def _bounds_area(bounds):
    nums = [int(v) for v in re.findall(r"\d+", bounds or "")]
    if len(nums) != 4:
        return float("inf")
    return max(0, nums[2] - nums[0]) * max(0, nums[3] - nums[1])


def _any_node_contains(tree, needle):
    # The smallest matching node: merged semantics nodes can span a whole
    # card, and tapping their centre would miss the actual tappable row.
    matches = [
        node
        for node in tree
        if needle in (node.get("text") or "") or needle in (node.get("content-desc") or "")
    ]
    if not matches:
        return None
    return min(matches, key=lambda n: _bounds_area(n.get("bounds", "")))


def lowest_labelled(tree, labels):
    """The lowest node with one of [labels]: a tab label also appears higher up, as on a "Today" list header."""
    return max(
        (node for node in tree if labelled([node], labels) is not None),
        key=lambda node: [int(value) for value in re.findall(r"\d+", node.get("bounds", ""))][1::2],
        default=None,
    )


def _tap_tab(package, labels, ready, description, seconds=90):
    node = wait_for(package, lambda tree: lowest_labelled(tree, labels), description + " tab", seconds)
    tap(node)
    time.sleep(2)
    if ready is not None:
        wait_for(package, ready, description + " screen", seconds)


# Job screen titles: the fixed ones, and «order number N» of an accepted or assigned job.
PRO_JOB_TITLES = {
    "Детали заказа", "Детали нового заказа", "Order details", "New job details",
    "Тапсырыс мәліметтері", "Жаңа тапсырыс мәліметтері",
    "Активный заказ", "Active order", "Белсенді тапсырыс",
}
PRO_NUMBER_TITLE = re.compile(r"(?:Заказ|Order|Тапсырыс) №\S+")
PRO_COMPLETE_LABEL = {"Работа выполнена"}  # slid like the other steps, then the review opens
PRO_ACTION_LABELS = {"Принять заказ", "Выезжаю", "Я на месте", "Начать работу"} | PRO_COMPLETE_LABEL
PRO_ACCEPT_LABEL = {"Принять заказ"}  # sent at once; older builds ask to confirm
# A slide control ignores a plain tap; this button under it marks the screen as having one.
PRO_SLIDE_ALTERNATIVE = {"Нажать вместо свайпа"}
# The confirmation screen of each step names its own button (apps/zangar_pro strings); "Подтвердить" is the dialog fallback.
PRO_CONFIRM_LABELS = {
    "Принять заказ", "Подтвердить выезд", "Подтвердить прибытие", "Начать выполнение работ", "Подтвердить",
}
# Completing a job opens one review screen; its slide completes the order, and is disabled while the price is open.
PRO_FINISH_SLIDE = {"Завершить заказ"}
PRO_JOB_DONE = {"Заказ успешно завершён"}
PRO_ESTIMATE_PENDING_PREFIX = "Клиент ещё не ответил по цене"


def pro_primary_action(tree):
    """The primary next-step button of the open Pro job (RU labels; the flow forces ru-RU)."""
    return labelled(tree, PRO_ACTION_LABELS)


def pro_slide(package, node):
    """Drag the slide control's thumb from its start to the far end."""
    x1, y = _bounds_point(node.get("bounds", ""), 0.08, 0.5)
    x2, _ = _bounds_point(node.get("bounds", ""), 0.97, 0.5)
    adb("shell", "input", "swipe", str(x1), str(y), str(x2), str(y), "600")


def pro_job_screen(tree):
    """The title of an open job screen: a fixed one, or the order number."""
    fixed = labelled(tree, PRO_JOB_TITLES)
    if fixed is not None:
        return fixed
    return next((node for node in tree for a in ("text", "content-desc") if PRO_NUMBER_TITLE.fullmatch(node.get(a) or "")), None)


def pro_first_job(tree):
    """The first fixture job card still to be worked on (titles carry the '· DEV' marker): a finished or cancelled one
    cannot be driven through the lifecycle, so it is taken only when there is nothing else.
    Flutter may expose the title as text or merged into the card's content-desc."""
    jobs = [node for node in tree if any("· DEV" in (node.get(a) or "") for a in ("text", "content-desc"))]
    finished = ("Выполнен", "Отмен")
    open_jobs = [node for node in jobs if not any(word in (node.get(a) or "") for a in ("text", "content-desc") for word in finished)]
    return first_found(*open_jobs, *jobs)


# What only the map screen shows (ru): its navigator button, or the note that the address has no point. Its header
# «Маршрут» is too common a word to tell the screen by.
PRO_MAP_TITLES = {"Открыть в навигаторе", "У адреса нет точки на карте"}



def _pro_map_detour(package, screen):
    """Open the address map of a fixture job and come back."""
    # Map detour (best-effort): tap the address row into the KUNDE map screen
    # and back. The native MapLibre view can hang the swiftshader emulator
    # (observed: partial accessibility dumps after opening the map), so a
    # detour timeout is logged with a debug frame and the lifecycle drive
    # continues from the job screen instead of failing the whole E2E.
    addr = wait_for(package, lambda tree: _any_node_contains(tree, "(тестовый адрес)"), "Pro E2E job address", 60)
    # The found node may be a merged semantics node spanning more than the
    # tappable address row, so tap several points across its bounds until
    # the map screen appears (the InkWell row is somewhere inside them).
    opened = False
    for fx in (0.5, 0.15, 0.85):
        tap_at(addr, fx, 0.5)
        time.sleep(3)
        if dismiss_notification_permission():  # the map screen asks for the location first; declining keeps the address map
            time.sleep(2)
        if labelled(nodes(package), PRO_MAP_TITLES) is not None:
            opened = True
            break
    if opened:
        time.sleep(6)
        capture_png(screen("e2e-map"))
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)
    else:
        print("Pro E2E map detour: map screen did not appear, continuing from the job screen", flush=True)
        capture_png(screen("e2e-debug-map"))
    wait_for(package, pro_job_screen, "Pro E2E back to job", 60)


def capture_pro_lifecycle(package, output, number=None):
    """Real UI E2E for Pro: open the first fixture job and drive every primary action
    (accept -> depart -> arrive -> start -> complete) through its confirmation dialog
    on the running app against live DEV, ending at the completion success screen.
    Screenshots: e2e-job, e2e-step-N after each confirmed action, e2e-done, e2e-orders."""
    orders_labels = {"Заказы", "Orders", "Тапсырыстар"}

    def screen(name):
        return output.with_name(output.stem.replace("-home", "-" + name) + output.suffix)

    adb("shell", "cmd", "uimode", "night", "no")
    time.sleep(5)
    _tap_tab(
        package,
        orders_labels,
        pro_orders_ready,
        "Pro E2E orders",
    )
    time.sleep(6)
    try:
        if number:  # the chain's order: its card carries the number
            wait_for(package, lambda tree: containing(tree, "Z-"), "Pro E2E job list", 180)
            job = dev_cross_app.find_scrolling(globals(), package, number, "Pro E2E chain job")
        else:
            job = wait_for(package, lambda tree: pro_first_job(tree), "Pro E2E first fixture job", 180)
    except RuntimeError:
        capture_png(screen("e2e-debug-orders"))
        dump = nodes(package)
        candidates = [
            n.get("text", "") or n.get("content-desc", "")
            for n in dump
            if "DEV" in (n.get("text") or "") or "DEV" in (n.get("content-desc") or "")
        ]
        samples = [(n.get("text") or n.get("content-desc") or "")[:40] for n in dump if (n.get("text") or n.get("content-desc"))][:15]
        print(f"Pro E2E debug: nodes={len(dump)} DEV-title nodes={candidates[:10]} samples={samples}", flush=True)
        raise
    tap_at(job, 0.5, 0.2)  # the top of the card: a new job carries its action button at the bottom
    time.sleep(2)
    wait_for(package, pro_job_screen, "Pro E2E job screen", 90)
    capture_png(screen("e2e-job"))
    if number:
        wait_for(package, lambda tree: containing(tree, number), "Pro E2E chain order number", 30)
    else:
        _pro_map_detour(package, screen)

    completed = False

    for step in range(1, 7):
        tree = nodes(package)
        if labelled(tree, PRO_JOB_DONE) is not None:
            completed = True
            break
        if _any_text_startswith(tree, PRO_ESTIMATE_PENDING_PREFIX) is not None:
            raise RuntimeError("Pro E2E blocked: an open estimate awaits the customer on this fixture job")
        action = wait_for(package, lambda t: pro_primary_action(t), f"Pro E2E step {step} action", 90)
        sliding = labelled(nodes(package), PRO_SLIDE_ALTERNATIVE) is not None
        reviewing = labelled([action], PRO_COMPLETE_LABEL) is not None
        if sliding and reviewing:
            pro_slide(package, action)
        elif sliding or labelled([action], PRO_ACCEPT_LABEL) is not None:
            if sliding:
                pro_slide(package, action)
            else:
                tap(action)
                time.sleep(2)
                confirm = labelled(nodes(package), PRO_CONFIRM_LABELS)
                if confirm is not None:
                    tap(confirm)
            time.sleep(4)
            capture_png(screen(f"e2e-step-{step}"))
            continue
        else:
            tap(action)
        time.sleep(2)
        try:
            confirm = wait_for(package, lambda t: labelled(t, PRO_CONFIRM_LABELS | PRO_FINISH_SLIDE), f"Pro E2E step {step} confirmation", 60)
            finishing = labelled([confirm], PRO_FINISH_SLIDE) is not None
            if finishing:
                time.sleep(5)  # the price is loaded before the slide is enabled
                capture_png(screen("e2e-report"))
                if labelled(nodes(package), PRO_SLIDE_ALTERNATIVE) is None:
                    raise RuntimeError("Pro E2E blocked: the order cannot be completed without an agreed amount")
        except RuntimeError:
            capture_png(screen(f"e2e-debug-step-{step}"))
            raise
        if finishing:
            pro_slide(package, confirm)
        else:
            tap(confirm)
        time.sleep(4)
        capture_png(screen(f"e2e-step-{step}"))
        if labelled(nodes(package), PRO_JOB_DONE) is not None:
            completed = True
            break
    if not completed:
        raise RuntimeError("Pro E2E did not reach the completion success screen")
    capture_png(screen("e2e-done"))
    back = wait_for(package, lambda t: labelled(t, {"К заказам"}), "Pro E2E back to orders", 60)
    tap(back)
    time.sleep(3)
    capture_png(screen("e2e-orders"))


# Markers of the optional read-only Pro sub-screens (apps/zangar_pro strings: jobDetails*, reviewsRow,
# ratingAvgLabel, reviewsEmptyTitle). The loaded reviews screen is recognised by its own content.
PRO_HOME_TAB = {"Сегодня", "Today", "Бүгін"}
PRO_PROFILE_TOP = {"Мои данные", "My data", "Менің деректерім"}
PRO_REVIEWS_ROW = {"Отзывы и рейтинг", "Пікірлер мен рейтинг", "Reviews and rating"}  # the profile row (V3.1)
PRO_REVIEWS_EMPTY = {"Отзывов пока нет", "No reviews yet", "Әзірге пікір жоқ"}
# With reviews the rating header is one accessibility label (the app's a11yRating); its captions are excluded.
PRO_RATING_LABEL = re.compile(r"Оценка [\d.,]+ из 5|Баға: 5-тен [\d.,]+|Rating [\d.,]+ out of 5")
PRO_OPTIONAL_ERRORS = (RuntimeError, subprocess.TimeoutExpired)


def _pro_back_to_tabs(package):
    """Press Back only while the bottom tab bar is covered by a pushed screen."""
    for _ in range(3):
        if labelled(nodes(package), PRO_HOME_TAB) is not None:
            return
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)


def capture_pro_job(package, screen, dark):
    """Optional and READ ONLY: the only taps are the first order card; no order action is ever pressed."""
    try:
        tap(wait_for(package, pro_first_job, "Pro first order card", 30))
        time.sleep(2)
        wait_for(package, pro_job_screen, "Pro job details", 60)
        time.sleep(3)
        capture_png(screen("job", dark))
        adb("shell", "input", "swipe", "540", "1700", "540", "600", "400")
        time.sleep(2)
        capture_png(screen("job-bottom", dark))
    except PRO_OPTIONAL_ERRORS as error:
        print(f"Pro job capture skipped: {redact_log_line(str(error))}", flush=True)
    finally:
        _pro_back_to_tabs(package)


def pro_reviews_loaded(tree):
    """The reviews screen is pushed over the tab bar; it shows the empty text or the rating header."""
    if labelled(tree, PRO_HOME_TAB) is not None:
        return None
    empty = labelled(tree, PRO_REVIEWS_EMPTY)
    if empty is not None:
        return empty
    return next((node for node in tree if PRO_RATING_LABEL.search(node.get("content-desc", ""))), None)


def capture_pro_reviews(package, screen, dark):
    """Optional and READ ONLY: the reviews sub-screen of the profile. The profile list keeps its
    scroll offset across tabs, so it is returned to the top for the next theme pass."""
    try:
        tap(_swipe_until_found(package, lambda tree: labelled(tree, PRO_REVIEWS_ROW), "Pro reviews row"))
        time.sleep(2)
        wait_for(package, pro_reviews_loaded, "Pro reviews screen", 60)
        time.sleep(3)
        capture_png(screen("reviews", dark))
    except PRO_OPTIONAL_ERRORS as error:
        print(f"Pro reviews capture skipped: {redact_log_line(str(error))}", flush=True)
    finally:
        _pro_back_to_tabs(package)
        _pro_scroll_profile_top(package)


PRO_TIME_OFF_ROW = {"Выходные дни", "Демалыс күндері", "Days off"}  # the schedule day row and the screen title


def pro_time_off_loaded(tree):
    """The days-off screen is pushed over the tab bar and carries the row's title."""
    if labelled(tree, PRO_HOME_TAB) is not None:
        return None
    return labelled(tree, PRO_TIME_OFF_ROW)


def capture_pro_time_off(package, screen, dark):
    """Optional and READ ONLY: opens the days-off list; no period is added or deleted."""
    try:
        tap(_swipe_until_found(package, lambda tree: labelled(tree, PRO_TIME_OFF_ROW), "Pro days off row"))
        time.sleep(2)
        wait_for(package, pro_time_off_loaded, "Pro days off screen", 60)
        time.sleep(3)
        capture_png(screen("time-off", dark))
    except PRO_OPTIONAL_ERRORS as error:
        print(f"Pro days off capture skipped: {redact_log_line(str(error))}", flush=True)
    finally:
        _pro_back_to_tabs(package)


def _pro_scroll_profile_top(package):
    for _ in range(6):
        if labelled(nodes(package), PRO_PROFILE_TOP) is not None:
            return
        adb("shell", "input", "swipe", "540", "700", "540", "1700", "400")
        time.sleep(1)


def enable_screen_lock():
    """The apps offer «Добавить Passkey» only on a device with a screen lock. The PIN protects a throwaway emulator.

    Called after sign-in, so the passkey offer that follows sign-in does not cover the tours.
    """
    adb("shell", "svc", "power", "stayon", "true")
    adb("shell", "locksettings", "set-pin", "1111")


def capture_pro_screens(package, output):
    """Pro sweep: the four landing tabs plus order details and reviews, in light and dark themes."""
    orders_labels = {"Заказы", "Orders", "Тапсырыстар"}
    schedule_labels = PRO_SCHEDULE_TAB
    profile_labels = {"Профиль", "Profile"}

    def screen(name, dark=False):
        base = output.stem.replace("-home", "-" + name)
        return output.with_name(base + ("-dark" if dark else "") + output.suffix)

    def sweep(dark):
        capture_png(screen("home", dark))
        _tap_tab(
            package,
            orders_labels,
            pro_orders_ready,
            "Pro orders",
        )
        time.sleep(3)
        capture_png(screen("orders", dark))
        _tap_tab(
            package,
            schedule_labels,
            lambda tree: labelled(tree, PRO_SCHEDULE_READY) is not None,
            "Pro schedule",
        )
        time.sleep(3)
        capture_png(screen("schedule", dark))
        _tap_tab(
            package,
            profile_labels,
            lambda tree: labelled(tree, {"Мои данные", "My data", "Менің деректерім"}) is not None,
            "Pro profile",
        )
        time.sleep(3)
        capture_png(screen("profile", dark))
        _tap_tab(package, PRO_HOME_TAB, None, "Pro home")

    adb("shell", "cmd", "uimode", "night", "no")
    time.sleep(10)  # dashboard content comes from the API: let it load before the picture
    sweep(dark=False)
    adb("shell", "cmd", "uimode", "night", "yes")
    time.sleep(5)
    sweep(dark=True)
    # Optional frames come last: losing the emulator here must not cost any of the landing tabs.
    _capture_pro_extras(package, screen)


def _capture_pro_extras(package, screen):
    # Job details in both themes first: the reviews step has twice taken the emulator down.
    steps = (
        ({"Заказы", "Orders", "Тапсырыстар"}, "Pro orders", capture_pro_job),
        (PRO_SCHEDULE_TAB, "Pro schedule", capture_pro_time_off),
        ({"Профиль", "Profile"}, "Pro profile", capture_pro_reviews),
    )
    try:
        for labels, name, capture in steps:
            for dark in (False, True):
                adb("shell", "cmd", "uimode", "night", "yes" if dark else "no")
                time.sleep(5)
                _tap_tab(package, labels, None, name)
                time.sleep(3)
                capture(package, screen, dark)
    except PRO_OPTIONAL_ERRORS as error:
        print(f"Pro optional capture stopped: {redact_log_line(str(error))}", flush=True)
    adb("shell", "cmd", "uimode", "night", "no")
    time.sleep(5)
    dev_pro_tour.run(sys.modules[__name__], package, screen)
    dev_pro_job_tour.run(sys.modules[__name__], package, screen)


NOTIFICATION_SETTINGS_ROW = {"Настройки уведомлений", "Notification settings", "Хабарландыру баптаулары"}
NOTIFICATION_SETTINGS_READY = {"Push-уведомления", "Push notifications", "Push-хабарландырулар"}
PROFILE_TAB = {"Профиль", "Profile"}
# Pro reaches its push settings through «Настройки» → «Уведомления».
PRO_SETTINGS_ROW = {"Настройки", "Settings", "Баптаулар"}
PRO_NOTIFICATIONS_ROW = {"Уведомления", "Notifications", "Хабарламалар"}


CONTROL_EVENTS = {"Event center", "Центр событий", "Оқиғалар орталығы"}
CONTROL_ORDERS_TAB = {"Orders", "Заказы", "Тапсырыстар"}
# On a phone the indicators are a section of their own in the "More" menu; the event center button sits there.
CONTROL_INDICATORS = {"Indicators", "Показатели", "Көрсеткіштер"}


def capture_control_screens(package, output):
    """Control sweep (read only): the indicators scrolled to the insights cards, the event center opened from them, and the orders list."""
    def shot(name):
        return output.with_name(output.stem.replace("-home", "-" + name) + output.suffix)

    try:
        adb("shell", "cmd", "uimode", "night", "no")
        time.sleep(8)
        capture_png(shot("today"))  # the sign-in landing: the phone shell's home
        _tap_tab(package, CONTROL_MORE, None, "Control more")
        time.sleep(1)
        tap(_swipe_drawer_until(package, lambda tree: labelled(tree, CONTROL_INDICATORS), "indicators"))
        time.sleep(14)  # DEV cold data loads take several seconds
        for _ in range(3):
            adb("shell", "input", "swipe", "540", "1700", "540", "500", "400")
            time.sleep(1)
        time.sleep(3)
        capture_png(shot("dashboard-insights"))
        for _ in range(3):
            adb("shell", "input", "swipe", "540", "500", "540", "1700", "400")
            time.sleep(1)
        tap(wait_for(package, lambda tree: labelled(tree, CONTROL_EVENTS), "Control event center button"))
        time.sleep(6)
        capture_png(shot("event-center"))
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)
        _tap_tab(package, CONTROL_ORDERS_TAB, None, "Control orders")
        time.sleep(6)
        capture_png(shot("orders"))
    except RuntimeError:
        label_dump(package)
        capture_png(output.with_name(output.stem + "-failure" + output.suffix))
        raise


CONTROL_SECTIONS = (
    ("problems", {"Problems", "Проблемные", "Мәселелі"}),
    ("clients", {"Clients", "Клиенты", "Клиенттер"}),
    ("business", {"Companies", "Компании", "Компаниялар", "Business", "Бизнес"}),
    ("specialists", {"Specialists", "Специалисты", "Мамандар"}),
    ("catalog", {"Catalog", "Каталог"}),
    ("finance", {"Finance", "Финансы", "Қаржы"}),
    ("disputes", {"Disputes & support", "Споры и поддержка", "Даулар және қолдау"}),
    ("reviews", {"Reviews", "Отзывы", "Пікірлер"}),
    ("marketing", {"Marketing", "Маркетинг"}),
    ("home-screen", {"Home screen", "Главный экран", "Басты экран"}),
    ("analytics", {"Analytics", "Аналитика"}),
    ("geography", {"Geography", "География"}),
    ("admins", {"Administrators", "Администраторы", "Әкімшілер"}),
    ("settings", {"Settings", "Настройки", "Баптаулар"}),
)


# Rows of the Settings "Platform" card that push a full screen (slots 112, 115, 117).
CONTROL_PLATFORM_SCREENS = (
    ("notification-channels", {"Notification channels and templates", "Каналы и шаблоны уведомлений", "Хабарлама арналары мен үлгілері"}),
    ("integrations", {"Integrations", "Интеграции", "Интеграциялар"}),
    ("maintenance", {"Maintenance", "Техническое обслуживание", "Техникалық қызмет көрсету"}),
)


def _capture_control_platform(package, shot, dark):
    """Opens each platform settings screen from the Settings section, captures it and goes back. Nothing is changed."""
    for name, labels in CONTROL_PLATFORM_SCREENS:
        tap(_swipe_until_found(package, lambda tree: labelled(tree, labels), name + " row"))
        time.sleep(10)
        capture_png(shot(name, dark))
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)


# Chips of the Marketing overview that open a list with its own back bar on a phone.
CONTROL_MARKETING_LISTS = (
    ("marketing-promos", {"Promo codes", "Промокоды", "Промокодтар"}),
    ("marketing-campaigns", {"Campaigns", "Кампании", "Науқандар"}),
)


def _capture_control_marketing(package, shot, dark):
    """Opens each marketing list from the overview, captures it and goes back. Nothing is changed."""
    for name, labels in CONTROL_MARKETING_LISTS:
        tap(wait_for(package, lambda tree: labelled(tree, labels), name + " chip", 30))
        time.sleep(10)
        capture_png(shot(name, dark))
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)


def capture_control_sections(package, output):
    """Control sweep (read only): every drawer section in light and dark themes; a section that fails is skipped and recorded."""
    def shot(name, dark):
        return output.with_name(output.stem.replace("-home", "-sec-" + name + ("-dark" if dark else "")) + output.suffix)

    failed = []
    for dark in (False, True):
        adb("shell", "cmd", "uimode", "night", "yes" if dark else "no")
        time.sleep(8)
        for name, labels in CONTROL_SECTIONS:
            try:
                _tap_tab(package, CONTROL_MORE, None, "Control more")
                time.sleep(1)
                tap(_swipe_drawer_until(package, lambda tree: labelled(tree, labels), name))
                time.sleep(14)  # DEV cold data loads take several seconds; a skeleton screen is not evidence
                capture_png(shot(name, dark))
                if name == "settings":
                    _capture_control_platform(package, shot, dark)
                if name == "marketing":
                    _capture_control_marketing(package, shot, dark)
            except RuntimeError as error:
                failed.append(f"{name}{'-dark' if dark else ''}: {error}")
                adb("shell", "input", "keyevent", "KEYCODE_BACK")
                time.sleep(2)
    if failed:
        print("Control sections not captured: " + "; ".join(failed))


def _swipe_drawer_until(package, match, description, attempts=6):
    for _ in range(attempts):
        node = match(nodes(package))
        if node is not None:
            return node
        adb("shell", "input", "swipe", "300", "1700", "300", "700", "400")
        time.sleep(1)
    raise RuntimeError(f"Timed out waiting for drawer item {description}")


def check_default_push_permission(package):
    # Android 14 records USER_SET even when the generic wait helper dismissed a
    # prompt. A silent denial and a fresh install must not be confused.
    state = adb("shell", "dumpsys", "package", package).decode("utf-8", "replace")
    line = next((row for row in state.splitlines()
                 if "android.permission.POST_NOTIFICATIONS: granted=" in row), "")
    if "granted=false" not in line or "flags=[" not in line or "USER_SET" in line or "USER_FIXED" in line:
        raise RuntimeError("Expected untouched notification permission after sign-in")


def verify_device_entry(role, package, output):
    check_default_push_permission(package)
    if role == "control":
        capture_notification_settings(role, package, output)
        check_default_push_permission(package)
        return
    titles = {"Уведомления", "Notifications", "Хабарландырулар", "Хабарламалар"}

    def inbox(tree):
        return labelled(tree, titles) is not None and not signed_in(tree, role) and editable(tree) is None

    for phase in ("cold", "warm"):
        if phase == "cold":
            adb("shell", "am", "force-stop", package)
        adb("shell", "am", "start", "-W", "-a", f"{package}.OPEN_INBOX", "-n", f"{package}/.MainActivity")
        wait_for(package, inbox, f"{phase} notifications route", 90)
        check_default_push_permission(package)
        capture_png(output.with_name(f"{role}-inbox-{phase}.png"))
        print(f"Verified {phase} inbox intent with notification permission untouched", flush=True)
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        wait_for(package, lambda tree: signed_in(tree, role), "return to signed-in shell", 60)


def capture_notification_settings(role, package, output):
    """Any role: open the notification settings from the real app and capture them in light and dark themes.
    The switches are only read; the synthetic account's stored settings are not changed."""
    def shot(dark):
        return output.with_name(output.stem.replace("-home", "-notification-settings") + ("-dark" if dark else "") + output.suffix)

    adb("shell", "cmd", "uimode", "night", "no")
    time.sleep(10)
    if role == "control":
        _tap_tab(package, CONTROL_MORE, None, "Control more tab")
        # The More tab opens a menu of sections; Settings is the one holding the profile and notification rows.
        time.sleep(1)
        settings = _swipe_drawer_until(package, lambda tree: labelled(tree, {"Настройки", "Settings", "Баптаулар"}), "Control settings section")
        tap(settings)
    else:
        _tap_tab(package, BUSINESS_PROFILE if role == "business" else PROFILE_TAB, None, f"{role} profile")
        if role == "business":
            # Device settings are behind the hub's settings button; it is icon-only, so it is found by id.
            tap(wait_for(package, lambda tree: identified(tree, BUSINESS_SETTINGS_ID), "Business settings button"))
        if role == "client":
            # The bell opens the inbox. Device settings are behind the profile gear.
            tap(wait_for(package, lambda tree: labelled(tree, {"Настройки", "Settings", "Баптаулар"}), "profile gear"))
            tap(wait_for(package, lambda tree: labelled(tree, {"Уведомления", "Notifications", "Хабарландырулар"}), "notification preferences"))
        if role == "pro":
            tap(_swipe_until_found(package, lambda tree: labelled(tree, PRO_SETTINGS_ROW), "Pro settings row"))
    time.sleep(2)
    labels = NOTIFICATION_SETTINGS_READY | {"Push-хабарламалар"} if role == "client" else NOTIFICATION_SETTINGS_ROW
    if role == "pro":
        labels = PRO_NOTIFICATIONS_ROW
    row = _swipe_until_found(package, lambda tree: labelled(tree, labels), "notification settings row", attempts=10)
    tap(row)
    # The Client row and the switch have the same label. Only the final page shows the hint.
    hints = {"Получать уведомления на это устройство", "Receive notifications on this device", "Осы құрылғыға хабарландыру алу"}
    wait_for(package, lambda tree: labelled(tree, hints), "notification settings screen")
    time.sleep(3)
    capture_png(shot(False))
    adb("shell", "cmd", "uimode", "night", "yes")
    time.sleep(5)
    capture_png(shot(True))


BUSINESS_ORDERS_TAB = {"Заказы", "Orders", "Тапсырыстар"}
BUSINESS_SEARCH_HINTS = {
    "Search by number, service or address",
    "Поиск по номеру, услуге или адресу",
    "Номер, услуга или адрес",
    "Нөмір, қызмет немесе мекенжай бойынша іздеу",
}
BUSINESS_EMPTY_ORDERS = {"No requests yet", "Заявок пока нет", "Әзірге өтінім жоқ"}
BUSINESS_HISTORY = {"Order history", "История заказа", "Тапсырыс тарихы"}
BUSINESS_DISPUTES = {"Disputes", "Споры", "Даулар"}
# An order screen (and the decision screen of a new one) names the order as "№Z-…"; the queue row has no "№".
BUSINESS_ORDER_TITLES = ("№Z-",)
# Only the decision screen of a new request offers this; its number row leads to the full order.
BUSINESS_NEW_ORDER_ACCEPT = {"Accept", "Принять", "Қабылдау"}
# Labels below are checked against the apps' localization by test_dev_login_capture.py.
CLIENT_SERVICES_TAB = {"Сервисы"}
# V3.1 127:103270 renames the order button on the service page; old builds keep the first label.
ORDER_BUTTON = {"Заказать услугу", "Выбрать время и заказать"}
BUSINESS_HOME_TAB = {"Today", "Сегодня", "Бүгін"}
# The home "Today" section link: drawn once the data is in, it opens the Today summary without scrolling.
BUSINESS_ACTIVITY_CALENDAR = {"Busy calendar", "Календарь занятости", "Жұмыс күнтізбесі"}
BUSINESS_COMPANY_EDIT = {"Edit company", "Редактировать компанию", "Компанияны өңдеу"}
BUSINESS_COMPANY_ROW = {"Company profile", "Профиль компании", "Компания профилі"}
BUSINESS_COMPANY_SAVE = {"Save changes", "Сохранить изменения", "Өзгерістерді сақтау"}
BUSINESS_SERVICES_ROW = {"Services", "Услуги", "Қызметтер"}
BUSINESS_TEAM_ANALYTICS_ROW = {"Team analytics", "Аналитика команды", "Команда аналитикасы"}
# Any of these rows proves the hub is on screen ("Бизнес" alone is also the tab).
BUSINESS_HUB_ROWS = BUSINESS_COMPANY_ROW | BUSINESS_SERVICES_ROW | BUSINESS_TEAM_ANALYTICS_ROW | BUSINESS_DISPUTES
BUSINESS_SETTINGS_ID = "open-app-settings"
BUSINESS_SERVICES_READY = {"Add a service", "Добавить услугу", "Қызмет қосу", "Find a service", "Найти услугу", "Қызметті табу"}
BUSINESS_ALL_SERVICES = {"All", "Все", "Барлығы"}  # the list opens on the active ones
BUSINESS_TEAM_STATS_READY = {"Completed", "Выполнено", "Орындалды"}
BUSINESS_EMPLOYEE_TITLE = {"Specialist", "Сотрудник", "Қызметкер"}
BUSINESS_EMPLOYEE_RATING = {"Rating", "Рейтинг"}
BUSINESS_EMPLOYEE_SCHEDULE_ROW = {"Work schedule", "График работы", "Жұмыс кестесі"}
BUSINESS_ACTIVITY_READY = {"Week", "Неделя", "Апта"}  # the week/month switch
BUSINESS_HOME_ORDERS = {"Today's orders", "Заказы на сегодня", "Бүгінгі тапсырыстар тізімі"}
PRO_SCHEDULE_TAB = {"Schedule", "Расписание", "Кесте"}
PRO_SCHEDULE_READY = {"Week", "Неделя", "Апта"}  # the day/week/month switch is on the screen in every mode
BUSINESS_MONDAY = {"Monday", "Понедельник", "Дүйсенбі"}  # the weekly editor spells weekdays out
# An icon-only button: Android 9+ reports its tooltip where uiautomator cannot read it, so it is found by id.
BUSINESS_CALL_CUSTOMER_ID = "order-call-customer"
# Post-sign-in locale switch for the Business tour (--business-locale): Android locale tag + the
# orders-tab label proving the shell re-rendered in the target language.
BUSINESS_LOCALES = {"ru": ("ru-RU", "Заказы"), "kk": ("kk-KZ", "Тапсырыстар")}


def _swipe_until_found(package, match, description, attempts=8):
    """Scroll a lazy list until [match] renders, then return its node."""
    for attempt in range(attempts):
        node = match(nodes(package))
        if node is not None:
            return node
        adb("shell", "input", "swipe", "540", "1700", "540", "700", "400")
        time.sleep(1)
    raise RuntimeError(f"Timed out waiting for {description}")


def _find_in_list(package, match, description):
    """A row of a list that may already be scrolled past it: look further down, then back up."""
    try:
        return _swipe_until_found(package, match, description, attempts=4)
    except RuntimeError:
        return _scroll_back_until_found(package, match, description)


def capture_business_screens(package, output):
    """Business sweep: orders list, an order detail with its server history, and the partner disputes list (light, plus dark orders)."""
    try:
        _business_flow(package, output)
    except RuntimeError:
        label_dump(package)
        capture_png(output.with_name(output.stem + "-failure" + output.suffix))
        raise


def identified(tree, identifier):
    return next((node for node in tree if node.get("resource-id") == identifier), None)


def _scroll_back_until_found(package, match, description, attempts=8):
    """Scroll towards the top until [match] renders, then return its node."""
    for _ in range(attempts):
        node = match(nodes(package))
        if node is not None:
            return node
        adb("shell", "input", "swipe", "540", "700", "540", "1700", "400")
        time.sleep(1)
    raise RuntimeError(f"Timed out waiting for {description}")


@contextlib.contextmanager
def _optional_step(package, step, failure_shot):
    """A failed step is logged, captured and skipped; BACK returns to the tab bar so the tour can go on."""
    try:
        yield
    except RuntimeError as error:
        print(f"Business {step} step skipped: {error}", flush=True)
        label_dump(package)
        with contextlib.suppress(RuntimeError, subprocess.TimeoutExpired):
            capture_png(failure_shot)
        for _ in range(3):
            if labelled(nodes(package), BUSINESS_PROFILE) is not None:
                break
            adb("shell", "input", "keyevent", "KEYCODE_BACK")
            time.sleep(2)


def capture_business_extra(package, output, minutes=26):
    """The V3.1 screens beyond the main Business sweep, read only; each screenshot is optional on its own."""
    global SWEEP_DEADLINE

    def screen(name):
        return output.with_name(output.stem.replace("-home", "-" + name) + output.suffix)

    SWEEP_DEADLINE = time.monotonic() + minutes * 60
    try:
        for extra in (dev_business_captures_services, dev_business_captures_team, dev_business_captures_orders):
            extra.capture(globals(), package, screen)
    finally:
        SWEEP_DEADLINE = None


def _business_flow(package, output):
    def screen(name, dark=False):
        base = output.stem.replace("-home", "-" + name)
        return output.with_name(base + ("-dark" if dark else "") + output.suffix)

    def orders_ready(tree):
        # Leaf accessibility nodes are falsy, so readiness must be `is not None` chains, never `or` of nodes.
        return (
            labelled(tree, BUSINESS_SEARCH_HINTS) is not None
            or containing(tree, "Z-") is not None
            or labelled(tree, BUSINESS_EMPTY_ORDERS) is not None
        )

    def open_first_order():
        # Prefer the Urgent card (the with_point fixture, which carries the map); the queue sorts by slot time.
        card = None
        for urgent_label in ("Urgent", "Срочный", "Шұғыл"):
            try:
                card = wait_for(package, lambda tree: containing(tree, urgent_label), "the urgent Business order card", 15)
                break
            except RuntimeError:
                pass
        if card is None:
            card = wait_for(package, lambda tree: containing(tree, "Z-"), "a Business order card", 60)
        tap(card)
        time.sleep(2)

        def details(tree):
            return first_found(*(containing(tree, title) for title in BUSINESS_ORDER_TITLES))

        # A pending order opens the decision screen; the full order is behind its number row.
        def opened_screen(tree):
            number = details(tree)
            return None if number is None else (number, labelled(tree, BUSINESS_NEW_ORDER_ACCEPT) is not None)

        number, deciding = wait_for(package, opened_screen, "Business order or its decision screen", 60)
        if deciding:
            tap(number)
            wait_for(
                package,
                lambda tree: details(tree) if labelled(tree, BUSINESS_NEW_ORDER_ACCEPT) is None else None,
                "Business order details",
                60,
            )

    def back():
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)

    adb("shell", "cmd", "uimode", "night", "no")
    time.sleep(5)
    _tap_tab(package, BUSINESS_ORDERS_TAB, orders_ready, "Business orders")
    time.sleep(3)
    capture_png(screen("orders"))
    # Team runs right after the orders list: the emulator has kept dying on a later step (run 51663881304).
    # Team list and the first specialist's profile with its server statistics card (best effort:
    # fixture specialist names are seed data, so a miss skips the step instead of failing the tour).
    employee_opened = False
    try:
        _tap_tab(package, {"Команда", "Team"}, None, "Business team")
        time.sleep(4)
        capture_png(screen("team"))
        # Team statistics (per-specialist aggregates), then back to the list for the employee step.
        stats_opened = False
        try:
            tap(_swipe_until_found(package, lambda tree: labelled(tree, {"Team statistics", "Статистика команды", "Команда статистикасы"}), "Business team statistics row"))
            time.sleep(2)
            stats_opened = True
            wait_for(
                package,
                lambda tree: labelled(tree, BUSINESS_TEAM_STATS_READY) is not None,
                "Business team statistics rows",
                90,
            )
            time.sleep(2)
            capture_png(screen("team-stats"))
        except RuntimeError as error:
            print(f"Business team statistics step skipped: {error}", flush=True)
        finally:
            if stats_opened:
                back()
        tap(wait_for(package, lambda tree: containing(tree, "Ерлан"), "a Business specialist card", 45))
        time.sleep(2)
        wait_for(
            package,
            lambda tree: labelled(tree, BUSINESS_EMPLOYEE_TITLE) is not None,
            "Business employee profile",
            60,
        )
        employee_opened = True
        # The statistics sit directly under the header (no swiping needed: swiping only
        # carries them out of the tree). A cold first call on the free tier can take a minute, so
        # poll in place for up to 150s, tapping Retry at most every 20s while the error text is
        # visible, until the loaded figures appear.
        stats_failed = {"Could not load statistics", "Не удалось загрузить статистику", "Статистиканы жүктеу мүмкін болмады"}
        retry_labels = {"Retry", "Повторить", "Қайталау"}
        deadline = time.monotonic() + 150
        last_retry_at = 0.0
        loaded = False
        while time.monotonic() < deadline:
            tree = nodes(package)
            if labelled(tree, BUSINESS_EMPLOYEE_RATING) is not None:
                loaded = True
                break
            retry_node = labelled(tree, retry_labels)
            if retry_node is not None and labelled(tree, stats_failed) is not None and time.monotonic() - last_retry_at > 20:
                tap(retry_node)
                last_retry_at = time.monotonic()
            time.sleep(3)
        if not loaded:
            raise RuntimeError("Business specialist statistics did not load")
        time.sleep(2)
        capture_png(screen("employee"))
        # Personal weekly schedule editor of the same specialist: the first row under the figures.
        # Swipe-search: KK labels are long and push rows below the fold (KK run 49129665074).
        tap(_swipe_until_found(package, lambda tree: labelled(tree, BUSINESS_EMPLOYEE_SCHEDULE_ROW), "Business specialist schedule row"))
        time.sleep(2)
        wait_for(
            package,
            lambda tree: labelled(tree, BUSINESS_MONDAY) is not None,
            "Business specialist schedule screen",
            60,
        )
        time.sleep(2)
        capture_png(screen("employee-schedule"))
        back()
        # Activity calendar of the same specialist (from the partner bookings list).
        tap(_find_in_list(package, lambda tree: labelled(tree, BUSINESS_ACTIVITY_CALENDAR), "Business activity calendar row"))
        time.sleep(2)
        wait_for(
            package,
            lambda tree: labelled(tree, BUSINESS_ACTIVITY_READY) is not None,
            "Business activity calendar",
            60,
        )
        time.sleep(2)
        capture_png(screen("employee-activity"))
        back()
    except RuntimeError as error:
        print(f"Business employee step skipped: {error}", flush=True)
        if employee_opened:
            label_dump(package)
            try:
                capture_png(screen("employee-failed"))
            except RuntimeError:
                pass  # diagnostics only; the tour continues best-effort
    finally:
        if employee_opened:
            back()
    for _ in range(3):  # a skipped team step can leave a nested screen open
        # Not the Orders label: the specialist profile has its own "Orders" chip.
        if labelled(nodes(package), BUSINESS_PROFILE) is not None:
            break
        back()
    _tap_tab(
        package,
        BUSINESS_PROFILE,
        lambda tree: labelled(tree, BUSINESS_HUB_ROWS) is not None,
        "Business profile",
    )
    time.sleep(2)
    with _optional_step(package, "company edit", screen("company-edit-failure")):
        tap(_find_in_list(package, lambda tree: labelled(tree, BUSINESS_COMPANY_ROW), "Business company row"))
        time.sleep(2)
        tap(wait_for(package, lambda tree: labelled(tree, BUSINESS_COMPANY_EDIT), "Business company edit button", 60))
        time.sleep(2)
        wait_for(package, lambda tree: editable(tree) is not None and labelled(tree, BUSINESS_COMPANY_SAVE) is not None, "Business company edit form", 60)
        time.sleep(2)
        capture_png(screen("company-edit"))
        back()
        back()  # the read-only company screen, back to the hub
    with _optional_step(package, "disputes", screen("disputes-failure")):
        tap(_swipe_until_found(package, lambda tree: labelled(tree, BUSINESS_DISPUTES), "Business disputes entry"))
        time.sleep(2)
        wait_for(
            package,
            lambda tree: any(_any_text_startswith(tree, t) is not None for t in ("All", "Все", "Барл"))
            or labelled(tree, {"No disputes", "Споров нет", "Даулар жоқ"}) is not None,
            "Business disputes screen",
            60,
        )
        time.sleep(3)
        capture_png(screen("disputes"))
        back()
    with _optional_step(package, "services", screen("services-failure")):
        tap(_find_in_list(package, lambda tree: labelled(tree, BUSINESS_SERVICES_ROW), "Business services row"))
        time.sleep(2)
        wait_for(
            package,
            lambda tree: labelled(tree, BUSINESS_SERVICES_READY) is not None or containing(tree, "· DEV") is not None,
            "Business services",
        )
        time.sleep(3)
        capture_png(screen("services"))
        if containing(nodes(package), "· DEV") is None:  # no active fixture service: look among all of them
            tap(wait_for(package, lambda tree: labelled(tree, BUSINESS_ALL_SERVICES), "Business all services filter", 30))
            time.sleep(2)
        tap(wait_for(package, lambda tree: containing(tree, "· DEV"), "a Business service card", 60))
        time.sleep(5)
        capture_png(screen("service-details"))  # gallery row, price and duration
        for _ in range(3):  # Services is a pushed screen: leave it too, the tab bar is under it
            if labelled(nodes(package), BUSINESS_PROFILE) is not None:
                break
            back()
    adb("shell", "cmd", "uimode", "night", "yes")
    time.sleep(5)
    _tap_tab(package, BUSINESS_ORDERS_TAB, orders_ready, "Business orders dark")
    time.sleep(3)
    capture_png(screen("orders", dark=True))
    # Order detail runs last: its native map has coincided with the emulator dying, which must not cost other screens.
    adb("shell", "cmd", "uimode", "night", "no")
    _tap_tab(package, BUSINESS_ORDERS_TAB, orders_ready, "Business orders")
    open_first_order()
    time.sleep(3)
    _swipe_until_found(package, lambda tree: labelled(tree, BUSINESS_HISTORY), "Business order history")
    time.sleep(2)
    capture_png(screen("order-detail"))
    # B2 call-through (mock on DEV, needs a masked name): scroll back up to the button the history swipe passed.
    try:
        tap(_scroll_back_until_found(package, lambda tree: identified(tree, BUSINESS_CALL_CUSTOMER_ID), "Business call customer button"))
        time.sleep(2)
        capture_png(screen("call-session"))
        back()  # dismiss the dialog
    except RuntimeError as error:
        print(f"Business call-through step skipped: {error}", flush=True)
    # The history screen behind the order's last row (BZ-V3-057); read only, optional like the steps around it.
    try:
        tap(_find_in_list(package, lambda tree: labelled(tree, BUSINESS_HISTORY), "Business order history row"))
        time.sleep(3)
        capture_png(screen("order-history"))
        back()
    except RuntimeError as error:
        print(f"Business order history step skipped: {error}", flush=True)
    # The Today tab (BZ-V3-020), read only.
    for _ in range(3):
        if labelled(nodes(package), BUSINESS_PROFILE) is not None:
            break
        back()
    with _optional_step(package, "today", screen("today-failure")):
        _tap_tab(package, BUSINESS_HOME_TAB, lambda tree: labelled(tree, BUSINESS_HOME_ORDERS), "Business home")
        time.sleep(3)
        capture_png(screen("today"))
    print("Business screens captured (orders, order detail with history, company edit, disputes, services, service photos)", flush=True)


def services_search_card(tree):
    """The search card of the Services hub; V3.1 127:102943 renames its hint, old builds keep the first one."""
    old = containing(tree, "Найти услугу или мастера")
    return old if old is not None else containing(tree, "Что нужно сделать?")


def open_client_catalog(package):
    """From the Services tab to the loaded catalog. Since V3.1 the tab is a hub whose search card opens the catalog."""
    wait_for(package, lambda tree: labelled(tree, {"Сантехника"}), "loaded Services catalog", 160)
    if editable(nodes(package)) is None:
        tap(wait_for(package, services_search_card, "Services search card", 60))
    wait_for(package, lambda tree: labelled(tree, {"Сантехника"}) if editable(tree) is not None else None, "loaded Services catalog", 160)


def verify_client_favorites(package):
    """Verify DEV writes by reloading the Services catalog in a fresh app process."""
    # Every fresh launch re-raises the Android 13+ notification prompt and declining it after a force-stop did not
    # work (runs 51015104628, 51017197958, 51019446636): grant the runtime permission up front so it never appears.
    adb("shell", "pm", "grant", package, "android.permission.POST_NOTIFICATIONS")
    def reload_home():
        # Home has no favourite hearts since Batch B: the first checkable heart is on the Services catalog.
        adb("shell", "am", "force-stop", package)
        adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
        # Every fresh launch re-raises the Android 13+ notification prompt, late (runs 51015104628, 51017197958);
        # the app tree is not empty behind it, so wait_for would never decline it: check on every poll instead.
        def services_or_decline(tree):
            tab = labelled(tree, CLIENT_SERVICES_TAB)
            if tab is None:
                dismiss_notification_permission()
            return tab
        try:
            tap(wait_for(package, services_or_decline, "Services tab", 120))
        except RuntimeError:
            capture_png(Path("dev-login-diagnostics") / "client-favorites-services-tab.png")  # the OTP is long gone here
            raise
        open_client_catalog(package)
        tap(wait_for(package, lambda tree: tightest(tree, "Сантехника"), "plumbing category", 60))
        return wait_for(package, favorite_control, "Client catalog favorite control", 160)[0]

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


def _capture_client_account_screens(package, screen, back):
    """Profile -> Settings -> agreement draft and account deletion. Both are only opened: nothing is submitted."""
    _tap_tab(package, {"Профиль", "Profile"}, lambda tree: labelled(tree, {"Настройки"}) is not None or labelled(tree, {"Адреса", "Addresses"}) is not None, "Client profile")
    tap(_swipe_until_found(package, lambda tree: labelled(tree, {"Настройки"}), "Settings menu entry"))
    for parent, row, title, name in (("Конфиденциальность", "Пользовательское соглашение", "Черновик", "terms-draft"),
                                     (None, "Удалить аккаунт", "Вы действительно", "delete-account")):
        if parent:
            tap(_swipe_until_found(package, lambda tree, label=parent: tightest(tree, label), parent))
        tap(_swipe_until_found(package, lambda tree, label=row: tightest(tree, label), row))
        wait_for(package, lambda tree, expected=title: containing(tree, expected), name, 60)
        time.sleep(2)
        capture_png(screen(name))
        back()
        if parent:
            back()
    back()


def capture_client_new_screens(package, output):
    """New-screen sweep in one login: full-screen search (all three tabs), Favorites, Security, dispute thread.

    Light theme only: this run proves the flows render against real DEV data; dark variants stay with the
    per-feature captures. Every screen must actually appear (label waits), so an empty DEV dataset still
    produces the honest empty-state screenshot instead of a silent pass.
    """
    def screen(name):
        return output.with_name(output.stem.replace("-home", "-" + name) + output.suffix)

    def back():
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)

    adb("shell", "cmd", "uimode", "night", "no")
    # --- Search (ref 31): catalog search submit opens the full-screen search carrying the query. ---
    tap(wait_for(package, lambda tree: labelled(tree, CLIENT_SERVICES_TAB), "Services tab", 90))
    try:
        open_client_catalog(package)
    except RuntimeError:
        capture_png(Path("dev-login-diagnostics") / "client-new-screens-services-catalog.png")  # the OTP is long gone here
        raise
    tap(wait_for(package, editable, "catalog search field"))
    enter("faucet")  # ASCII only through adb: matches the English titles of the seeded services
    time.sleep(1)
    adb("shell", "input", "keyevent", "KEYCODE_ENTER")  # submit opens the full-screen search
    wait_for(package, lambda tree: containing(tree, "Найдено"), "full-screen search services", 90)  # «Найдено: N» on the search screen
    time.sleep(4)
    # No hide_keyboard() here: its BACK pops the search route itself when the IME state races the push
    # (run 49032844523 landed back on the catalog). The keyboard overlay is acceptable evidence.
    capture_png(screen("search-services"))
    # Clear the query so the Masters/Companies tabs show the seeded fixture rows, not an empty result.
    tap(wait_for(package, lambda tree: labelled(tree, {"Очистить поиск"}), "clear search query", 60))
    time.sleep(3)
    tap(wait_for(package, lambda tree: tightest(tree, "Мастера"), "Masters tab", 60))
    time.sleep(3)
    capture_png(screen("search-masters"))
    tap(wait_for(package, lambda tree: tightest(tree, "Компании"), "Companies tab", 60))
    time.sleep(3)
    capture_png(screen("search-companies"))
    # V3.1 search has no back arrow: it keeps the app's tab bar, so the profile tab below leaves it.
    hide_keyboard()  # the keyboard covers the tab bar
    time.sleep(2)
    # --- Favorites screen from the profile menu. ---
    _tap_tab(package, {"Профиль", "Profile"}, lambda tree: labelled(tree, {"Избранное"}) is not None or labelled(tree, {"Адреса", "Addresses"}) is not None, "Client profile")
    entry = _swipe_until_found(package, lambda tree: labelled(tree, {"Избранное", "Favorites"}), "Favorites menu entry")
    tap(entry)
    time.sleep(1)
    wait_for(package, lambda tree: labelled(tree, {"Избранное", "Favorites"}) is not None and (containing(tree, "Пока нет избранных") is not None or editable(tree) is None), "Favorites screen", 60)
    time.sleep(3)
    capture_png(screen("favorites-screen"))
    back()
    # --- Security hub from the profile menu (unavailable state is a valid capture until provisioned). ---
    # V3.1 moved Security from the profile menu into Settings.
    tap(_swipe_until_found(package, lambda tree: labelled(tree, {"Настройки", "Settings"}), "Settings menu entry"))
    tap(_swipe_until_found(package, lambda tree: tightest(tree, "Безопасность"), "Security settings row"))
    time.sleep(1)
    wait_for(
        package,
        lambda tree: containing(tree, "Активные устройства") is not None
        or containing(tree, "Способ входа") is not None
        or containing(tree, "Активных сессий нет") is not None
        or containing(tree, "Не удалось загрузить данные безопасности") is not None
        or containing(tree, "Could not load security data") is not None
        or containing(tree, "не настроено") is not None
        or containing(tree, "not configured") is not None,
        "Security screen",
        60,
    )
    time.sleep(3)
    capture_png(screen("security"))
    back()
    back()  # Settings -> profile
    _capture_client_account_screens(package, screen, back)
    # --- Dispute thread: first completed order whose history carries the thread entry. ---
    _tap_tab(package, {"Заказы", "Orders", "Тапсырыстар"}, lambda tree: containing(tree, "Z-") is not None or labelled(tree, {"Выполненные", "Completed"}) is not None, "Client orders")
    tap(wait_for(package, lambda tree: tightest(tree, "Выполненные"), "Completed tab", 60))
    time.sleep(3)
    opened = False
    seen_orders = set()
    for _attempt in range(20):  # the disputed order sinks as newer orders are completed
        target = _dispute_hunt_target(nodes(package), seen_orders)
        if target is None:
            adb("shell", "input", "swipe", "540", "1700", "540", "700", "400")
            time.sleep(2)
            continue
        seen_orders.add(target[0])
        open_completed_order(target[0], target[1])
        time.sleep(2)
        try:
            wait_for(package, lambda tree: labelled(tree, {"История заказа"}) is not None, "order history", 120)
        except RuntimeError:
            # Show what the tap actually opened before failing the hunt (run 49096330017).
            capture_png(screen("thread-diagnostic"))
            label_dump(package)
            raise
        # The completion block (and its thread button) can sit below the fold: scroll the history too.
        entry = None
        for _scroll in range(4):
            entry = tightest(nodes(package), "Открыть переписку")
            if entry is not None:
                break
            adb("shell", "input", "swipe", "540", "1700", "540", "700", "400")
            time.sleep(1)
        if entry is not None:
            tap(entry)
            opened = True
            break
        back()
        adb("shell", "input", "swipe", "540", "1700", "540", "700", "400")
        time.sleep(2)
    if not opened:
        raise RuntimeError("No completed DEV order with an open dispute thread was found (run home-services-dev-device-fixtures first)")
    wait_for(package, lambda tree: labelled(tree, {"Детали спора"}) is not None, "dispute thread screen", 60)
    time.sleep(3)
    capture_png(screen("dispute-thread"))
    print("New Client screens captured (search x3, favorites screen, security, account, dispute thread)", flush=True)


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
    capture_png(Path("dev-login-diagnostics") / f"client-chip-{name}.png")
    raise RuntimeError(f"Timed out waiting for the {name} chip")


def category_services_shown(package, name):
    def shown(tree):
        title = containing(tree, f"Услуги в категории «{name}»")
        return title if title is not None and editable(tree) is not None else None

    return wait_for(package, shown, f"{name} service list", 120)


def capture_client_catalog(package, output):
    """The universal catalog: chips -> concrete services per category, search results, details and back with the state kept."""
    tap(wait_for(package, lambda tree: labelled(tree, CLIENT_SERVICES_TAB), "Services tab"))
    open_client_catalog(package)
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
    # No hide_keyboard() here: the IME state can already read "hidden" while the keyboard animates away, and a BACK keypress then
    # pops the Services tab back to the tab it was opened from (Profile in this flow; run 51046740666). The chips sit above the IME.
    time.sleep(3)
    try:
        # V3.1: the cleared catalog is the category tiles, without the chip row (run 53180371484).
        wait_for(package, lambda tree: labelled(tree, {"Сантехника"}), "category tiles after clearing search", 60)
    except RuntimeError:
        capture_png(Path("dev-login-diagnostics") / "client-catalog-after-clear.png")
        raise
    # Plumbing -> faucet service -> details -> back keeps the category.
    tap(chip(package, "Сантехника"))
    category_services_shown(package, "Сантехника")
    card = wait_for(package, lambda tree: containing(tree, "Установка смесителя"), "faucet service card", 60)
    tap(card)
    wait_for(package, lambda tree: labelled(tree, ORDER_BUTTON), "service details from the catalog", 120)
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


def first_found(*nodes_or_none):
    """The first node that was found. `a or b` must not be used for this: an element without children is falsy."""
    return next((node for node in nodes_or_none if node is not None), None)


def tightest(tree, fragment):
    """The smallest node containing [fragment]: a card merges its children into one description, a button inside it must win."""
    def area(node):
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "0 0 0 0")))
        return (x2 - x1) * (y2 - y1)

    found = [n for n in tree if any(fragment in n.get(a, "") for a in ("text", "content-desc")) and area(n) > 0]
    return min(found, key=area) if found else None


def payable_completed_card(tree):
    """The first completed card that can actually be paid: a server final price and no review yet.

    Cards are grouped by the vertical position of their "Заказ №" header, so a reviewed order with a price and an
    unpriced order with a rating button are both skipped even when they share a service title."""

    def bounds(node):
        values = list(map(int, re.findall(r"\d+", node.get("bounds", ""))))
        return tuple(values[:4]) if len(values) == 4 else (0, 0, 0, 0)

    headers = sorted(
        ((bounds(n)[1], n) for n in tree if "Заказ №" in (n.get("text", "") + n.get("content-desc", ""))),
        key=lambda item: item[0],
    )
    for index, (top, header) in enumerate(headers):
        bottom = headers[index + 1][0] if index + 1 < len(headers) else 10 ** 9
        segment = [n for n in tree if top <= bounds(n)[1] < bottom]
        labels = [n.get("text", "") + "\n" + n.get("content-desc", "") for n in segment]
        if any("Итоговая стоимость" in label for label in labels) and any("Оценить мастера" in label for label in labels):
            return next((n for n in segment if "· DEV" in (n.get("text", "") + n.get("content-desc", ""))), header)
    return None


def capture_client_details(package, output):
    """Open the seeded faucet service from Home, check the real details screen and capture it in light and dark."""
    # Home no longer lists services (Batch B redesign): open them from the Services tab, plumbing category.
    tap(wait_for(package, lambda tree: labelled(tree, CLIENT_SERVICES_TAB), "Services tab", 90))
    open_client_catalog(package)
    time.sleep(3)
    tap(wait_for(package, lambda tree: tightest(tree, "Сантехника"), "plumbing category", 60))
    time.sleep(3)
    card = wait_for(package, lambda tree: containing(tree, "Установка смесителя"), "faucet service card", 120)
    tap(card)

    def opened(tree):
        return labelled(tree, ORDER_BUTTON) is not None and labelled(tree, {"Что входит"}) is not None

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


def label_dump(package):
    """Visible labels for the log when a step times out. Only used after sign-in: the OTP field is never on screen then."""
    seen = []
    for node in nodes(package):
        for attribute in ("text", "content-desc"):
            for line in node.get(attribute, "").splitlines():
                line = line.strip()
                if line and line not in seen:
                    seen.append(line)
    print("Visible labels: " + " | ".join(seen[:60]), flush=True)


def welcome_shown(tree):
    """The first welcome page, before and after it became the single screen of 127:102731 (its title wraps to two lines)."""
    titles = ("Все услуги для вашего дома", "All home services in one place", "несколько касаний", "few taps")
    return any(containing(tree, title) is not None for title in titles)


def address_field(tree):
    """The checkout address field, or the restored address in it.

    «Укажите адрес» is the field's hint and, in newer builds, also the screen title: only a node from «Улица и дом» down counts.
    """
    def top(node):
        values = re.findall(r"\d+", node.get("bounds", ""))
        return int(values[1]) if len(values) == 4 else 0

    label = containing(tree, "Улица и дом")
    if label is None:
        return None
    below = [node for node in tree if top(node) >= top(label)]
    return first_found(containing(below, "Укажите адрес"), containing(below, "Abaya_1"))


def toggle_variants(package, output, name, ready):
    """Light Russian, dark Russian, Kazakh and English captures of the current checkout screen, then back to light Russian."""
    capture_png(output.with_name(f"{output.stem}-{name}{output.suffix}"))
    adb("shell", "cmd", "uimode", "night", "yes")
    time.sleep(4)
    capture_png(output.with_name(f"{output.stem}-{name}-dark{output.suffix}"))
    adb("shell", "cmd", "uimode", "night", "no")
    for code, locale in (("kk", "kk-KZ"), ("en", "en-US")):
        adb("shell", "cmd", "locale", "set-app-locales", package, "--locales", locale)
        time.sleep(4)
        capture_png(output.with_name(f"{output.stem}-{name}-{code}{output.suffix}"))
    adb("shell", "cmd", "locale", "set-app-locales", package, "--locales", "ru-RU")
    wait_for(package, ready, f"Russian {name} screen", 60)


def free_slot(tree):
    """First bookable time chip of the chosen day ("14:00"; a busy one carries the "Занято" mark in its label)."""
    for node in tree:
        label = node.get("text", "") or node.get("content-desc", "")
        if node.get("clickable") == "true" and re.fullmatch(r"\d{2}:\d{2}", label.strip()):
            return node
    return None


def day_chips(tree):
    """Day chips of the booking form: weekday and number in one node."""
    chips = []
    for node in tree:
        label = node.get("content-desc", "") or node.get("text", "")
        if node.get("clickable") == "true" and re.fullmatch(r"[^\s]{1,4}\s\d{1,2}", label.strip()):
            chips.append(node)
    return chips


ORDER_NUMBER = re.compile(r"Z-\d{6,}")


def capture_client_city(package, output):
    """Wrapper that keeps a screenshot and the visible labels when a city step times out (run 51148612510 left neither)."""
    try:
        _city_flow(package, output)
    except RuntimeError:
        label_dump(package)
        capture_png(output.with_name(output.stem + "-failure" + output.suffix))
        raise


def _city_flow(package, output):
    """Real city-picker E2E on DEV: open the picker from the Home header, switch the fixture account
    to Astana and back to Almaty (restored at the end), in light and dark."""
    def shot(name):
        time.sleep(4)
        capture_png(output.with_name(f"{output.stem}-{name}{output.suffix}"))

    def open_picker(city_text, description):
        tap(wait_for(package, lambda tree: containing(tree, city_text), description, 90))
        wait_for(package, lambda tree: containing(tree, "Выберите город"), "city picker", 60)

    adb("shell", "cmd", "uimode", "night", "no")
    # Sign-in arrives via the guest profile, so the shell opens on Profile (run 51152174401 timed out here): go Home first.
    tap(wait_for(package, lambda tree: labelled(tree, {"Главная", "Home"}), "home tab", 60))
    time.sleep(10)  # Home loads the current city from the API
    open_picker("Алматы", "current city in the Home header")
    shot("city-light")
    tap(wait_for(package, lambda tree: containing(tree, "Астана"), "Astana tile", 60))
    wait_for(package, lambda tree: containing(tree, "Астана"), "home header switched to Astana", 90)
    time.sleep(3)
    shot("city-switched")
    open_picker("Астана", "switched city in the Home header")
    tap(wait_for(package, lambda tree: containing(tree, "Алматы"), "Almaty tile", 60))
    wait_for(package, lambda tree: containing(tree, "Алматы"), "home header restored to Almaty", 90)
    adb("shell", "cmd", "uimode", "night", "yes")
    time.sleep(3)
    open_picker("Алматы", "current city in the Home header (dark)")
    shot("city-dark")
    print("City picker captured (light, switched, dark; Almaty restored)", flush=True)


def capture_client_orders(package, output, verify_pay=False):
    """Real orders E2E on DEV (needs home-services-dev-orders-fixtures): the Orders tab in all three tabs, search, the order history of
    an active order, the review screen of a completed one and the published-review state, in light and dark. Read-only on the server
    except that no review is sent here (the fixtures hold one reviewed and one unreviewed order)."""
    try:
        _orders_flow(package, output, verify_pay=verify_pay)
    except RuntimeError:
        label_dump(package)
        capture_png(output.with_name(output.stem + "-failure" + output.suffix))
        raise


def _orders_flow(package, output, verify_pay=False):
    def shot(name):
        time.sleep(4)
        capture_png(output.with_name(f"{output.stem}-{name}{output.suffix}"))

    def go(fragment, description, seconds=60):
        node = wait_for(package, lambda tree: containing(tree, fragment), description, seconds)
        tap(node)

    def back():
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)

    def reveal(match, description):
        """The payment screen is a list: swipe up until the wanted node is in the accessibility tree."""
        for _ in range(4):
            try:
                return wait_for(package, match, description, 8)
            except RuntimeError:
                adb("shell", "input", "swipe", "540", "1600", "540", "900", "400")
        return wait_for(package, match, description, 20)

    def pay_flow():
        # Direct payment of the completed fixture order: choose a method, report "I paid" and stop at "awaiting
        # confirmation". Only the business can confirm, so the client capture never shows a paid order it made itself.
        go("Выполненные", "completed tab for payment")
        wait_for(package, lambda tree: containing(tree, "Оценить мастера"), "completed orders for payment", 60)
        tap(wait_for(package, payable_completed_card, "completed payable order card", 60))
        wait_for(package, lambda tree: containing(tree, "История заказа"), "completed order history", 60)
        try:
            tap(wait_for(package, lambda tree: labelled(tree, {"Подтвердить выполнение"}), "confirm completion", 20))
        except RuntimeError:
            pass  # already confirmed on a previous capture run
        # The button names the payment state on a repeated run.
        entry = {"Оплатить заказ", "Оплата ждёт подтверждения", "Оплата подтверждена · детали"}
        tap(wait_for(package, lambda tree: labelled(tree, entry), "pay button in order history", 60))
        wait_for(package, lambda tree: containing(tree, "Оплата заказа"), "payment screen", 60)
        shot("pay-light")

        def state(tree):
            for name, fragment in (("claim", "Я оплатил"), ("awaiting", "Ожидает подтверждения бизнесом"),
                                   ("confirmed", "Оплата подтверждена бизнесом"), ("choose", "Выбрать этот способ")):
                if containing(tree, fragment) is not None:
                    return name
            return None

        current = reveal(state, "direct payment state")
        if current == "choose":
            tap(reveal(lambda tree: labelled(tree, {"Выбрать этот способ"}), "choose payment method"))
            current = "claim"
        if current == "claim":
            tap(reveal(lambda tree: containing(tree, "Я оплатил"), "report payment button"))
            tap(wait_for(package, lambda tree: labelled(tree, {"Да, оплатил"}), "payment report confirmation", 30))
            reveal(lambda tree: containing(tree, "Ожидает подтверждения бизнесом"), "awaiting business confirmation")
            current = "awaiting"
        shot("pay-confirmed-light" if current == "confirmed" else "pay-awaiting-light")
        back()
        back()

    for night in ("no", "yes"):
        adb("shell", "cmd", "uimode", "night", night)
        suffix = "dark" if night == "yes" else "light"
        go("Заказы", "Orders navigation")
        wait_for(package, lambda tree: containing(tree, "Мои заказы"), "orders title", 60)
        # The restored navigation state may reopen on the previously selected tab (e.g. Completed after the light
        # iteration), and service titles exist on every tab, so select Active explicitly and wait for a stage label
        # that only active cards render.
        go("Активные", "active tab")
        wait_for(package, lambda tree: containing(tree, "Заказ № "), "active orders", 90)
        shot(f"active-{suffix}")
        go("Выполненные", "completed tab")
        wait_for(package, lambda tree: containing(tree, ", Выполнен, "), "completed orders", 60)
        shot(f"completed-{suffix}")
        go("Отменённые", "cancelled tab")
        wait_for(package, lambda tree: containing(tree, ", Отменён, "), "cancelled order", 60)
        shot(f"cancelled-{suffix}")
        go("Активные", "active tab")
        wait_for(package, lambda tree: containing(tree, "Заказ № "), "active orders again", 60)
        if suffix == "light":
            field = wait_for(package, editable, "search field", 30)
            tap(field)
            enter("Z-1")
            hide_keyboard()
            shot("search")
            go("Закрыть поиск", "close search")
        card = wait_for(package, lambda tree: first_found(containing(tree, "Замена"), containing(tree, "Прочистка")), "an order card", 60)
        tap(card)
        wait_for(package, lambda tree: containing(tree, "История заказа"), "order history", 60)
        shot(f"history-{suffix}")
        adb("shell", "input", "swipe", "540", "1700", "540", "600", "400")
        shot(f"history-scrolled-{suffix}")
        back()
        if suffix == "light":
            # an order still awaiting a master can be changed or cancelled: open it and show the sheet (nothing is confirmed)
            # newer active orders push it below the fold (run 53101393687)
            tap(_swipe_until_found(package, lambda tree: containing(tree, ", Подтверждён, "), "confirmed order card"))
            go("Изменить или отменить заказ", "change or cancel button")
            shot("change-cancel")
            back()
            back()
            for _ in range(4):  # back to the tabs at the top of the list
                adb("shell", "input", "swipe", "540", "700", "540", "1700", "300")
            time.sleep(2)
        go("Выполненные", "completed tab")
        wait_for(package, lambda tree: containing(tree, "Оценить мастера"), "rate-master button", 60)
        time.sleep(5)  # the list refreshes after coming back; tap only once the layout has settled
        rate = wait_for(package, lambda tree: tightest(tree, "Оценить мастера"), "rate-master button", 30)
        capture_png(output.with_name(f"{output.stem}-pre-rate-{suffix}{output.suffix}"))
        tap(rate)
        time.sleep(3)
        capture_png(output.with_name(f"{output.stem}-post-rate-{suffix}{output.suffix}"))
        wait_for(package, lambda tree: containing(tree, "Отправить отзыв"), "review screen", 60)
        shot(f"review-{suffix}")  # nothing is sent: the stars stay empty
        back()
        if verify_pay and suffix == "light":
            pay_flow()
        if night == "no":
            print("Orders screens captured (light)", flush=True)
    print("Orders screens captured (light and dark)", flush=True)


def restart(package):
    adb("shell", "am", "force-stop", package)
    adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")


CHECKOUT_SERVICE = "Замена кухонного смесителя"


def _bounds_height(bounds):
    numbers = [int(value) for value in re.findall(r"\d+", bounds or "")]
    return numbers[3] - numbers[1] if len(numbers) == 4 else 0


def _dispute_hunt_target(tree, seen):
    """The next unvisited order on screen that can be opened safely. A card cut by the header shows only its lower part, where
    a tap lands on «Оценить мастера» (runs 53097337766, 53125702112): it comes back whole on a later scroll."""
    for node in tree:
        bounds = node.get("bounds", "")
        found = re.search(r"Z-\d+", node.get("text", "") + node.get("content-desc", ""))
        if not found or found.group(0) in seen:
            continue
        is_button = int(re.findall(r"\d+", bounds)[0]) > 70
        if _bounds_height(bounds) >= (100 if is_button else 300):
            return found.group(0), node
    return None


def open_completed_order(number, node):
    """Opens the card of a completed order, not its «Оценить мастера» button. The node that carries the order number can be
    that button (runs 53090136124, 53091294087): it is inset from the card edge, and then the tap goes above it."""
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
    print(f"DEV dispute hunt: order {number} node bounds {node.get('bounds')}", flush=True)
    if x1 > 70:  # a card starts at x≈54, its button at x≈94
        adb("shell", "input", "tap", str((x1 + x2) // 2), str(y1 - 200))
    else:
        tap_at(node, 0.5, 0.2)


def open_faucet_from_catalog(package, swipes=12):
    """Home no longer lists service cards: open the catalog and scroll to the seeded faucet service.
    It is the fixture business's own offer, so Business and Pro can take the order further."""
    tap(wait_for(package, lambda tree: labelled(tree, CLIENT_SERVICES_TAB), "Services tab", 120))
    open_client_catalog(package)
    time.sleep(5)
    searched = False
    for _ in range(swipes):
        tree = nodes(package)
        card = containing(tree, CHECKOUT_SERVICE)
        if card is not None:
            tap(card)
            return
        # The demo services have no category, so the catalog's category lists never hold them: search for their mark.
        field = None if searched else editable(tree)
        if field is not None:
            tap(field)
            adb("shell", "input", "text", "DEV")
            searched = True
        else:
            # Above the keyboard, which the search field keeps open.
            adb("shell", "input", "swipe", "540", "1400", "540", "600", "400")
        time.sleep(3)
    raise RuntimeError("Timed out waiting for faucet service card")


def capture_client_checkout(package, output):
    """Real checkout E2E on DEV: service -> time -> description -> urgent -> address -> confirm -> order placed -> track -> Home ->
    restart -> the order is listed once. The address is typed by hand so the run does not depend on the public geocoder."""
    try:
        _checkout_flow(package, output)
    except RuntimeError:
        label_dump(package)
        capture_png(output.with_name(output.stem + "-failure" + output.suffix))
        raise


def _checkout_time(package):
    """Tomorrow's first free slot (today may have none left), unless a restored draft already has a time."""
    if labelled(nodes(package), {"Выберите время"}) is None:
        return
    chips = wait_for(package, lambda tree: day_chips(tree) if len(day_chips(tree)) > 1 else None, "day chips", 30)
    tap(_first_free_slot(package, chips[1:]))
    wait_for(package, lambda tree: True if tree and labelled(tree, {"Выберите время"}) is None else None, "chosen time", 30)


def _first_free_slot(package, days):
    """The first free slot of the first of [days] that has one: a day off shows no slots at all."""
    for day in days:
        tap(day)
        try:
            return wait_for(package, free_slot, "free time slot", 20)
        except RuntimeError:
            print("No free time on this day, trying the next one", flush=True)
    raise RuntimeError("Timed out waiting for a free time slot on the visible days")


def _checkout_address(package, output):
    """Opens the address page from its row, types an address if the draft has none and saves back to the checkout."""
    tap(_find_in_list(package, lambda tree: first_found(containing(tree, "Укажите адрес"), containing(tree, "Abaya_1")), "address row"))
    on_address = lambda tree: containing(tree, "Улица и дом") is not None  # the title differs between builds
    wait_for(package, on_address, "address step", 60)
    time.sleep(6)  # tiles come from the public OSM server
    toggle_variants(package, output, "2-address", on_address)
    # The restored draft may already hold the typed address: only type it when the field still asks for one.
    field = wait_for(package, address_field, "address field or the restored address", 30)
    if "Укажите адрес" in (field.get("text", "") + field.get("content-desc", "")):
        tap(field)
        tap(wait_for(package, editable, "address search field", 30))
        enter("Abaya_1")
        time.sleep(3)
        hide_keyboard()
        tap(wait_for(package, lambda tree: containing(tree, "как адрес"), "use typed address", 30))
        wait_for(package, lambda tree: containing(tree, "Abaya_1"), "typed address on the form", 30)
    capture_png(output.with_name(output.stem + "-2-address-filled" + output.suffix))
    tap(wait_for(package, lambda tree: labelled(tree, {"Сохранить адрес"}), "save address button"))


def _checkout_extras(package):
    """Urgency and the description. A draft restored from an earlier run keeps both: entering again would undo them."""
    row = _find_in_list(package, lambda tree: containing(tree, "Описание и фото"), "description row")
    if "E2E_checkout_check" in row.get("text", "") + row.get("content-desc", ""):
        return
    tap(_scroll_back_until_found(package, lambda tree: containing(tree, "Срочный заказ"), "urgent switch"))
    time.sleep(2)
    tap(_find_in_list(package, lambda tree: containing(tree, "Описание и фото"), "description row"))
    tap(wait_for(package, editable, "description field"))
    enter("E2E_checkout_check")
    hide_keyboard()
    tap(wait_for(package, lambda tree: labelled(tree, {"Готово"}), "done button"))
    wait_for(package, lambda tree: labelled(tree, {"Отправить заказ"}), "back on checkout")


def _checkout_flow(package, output):
    adb("shell", "cmd", "uimode", "night", "no")
    # Sign-in now arrives via the guest profile, so the shell opens on the Profile tab (runs 49114022093/
    # 49114642310 timed out here on Profile). Go Home explicitly first.
    tap(wait_for(package, lambda tree: labelled(tree, {"Главная", "Home"}), "home tab", 60))
    time.sleep(10)  # Home loads its featured cards from the API
    open_faucet_from_catalog(package)
    wait_for(package, lambda tree: labelled(tree, ORDER_BUTTON), "service details", 120)
    tap(labelled(nodes(package), ORDER_BUTTON))
    on_details = lambda tree: labelled(tree, {"Оформление заказа"}) is not None and labelled(tree, {"Дата и время"}) is not None
    wait_for(package, on_details, "checkout details", 60)
    time.sleep(3)
    toggle_variants(package, output, "1-details", on_details)

    _checkout_time(package)
    _checkout_address(package, output)
    _checkout_extras(package)
    capture_png(output.with_name(output.stem + "-1-details-filled" + output.suffix))
    # Since #1572 the checkout is one screen: the pinned button sends the order, there is no confirmation step.
    tap(wait_for(package, lambda tree: labelled(tree, {"Отправить заказ"}), "send order button"))

    # order placed: the number comes from the server
    placed = lambda tree: labelled(tree, {"Заказ оформлен!"}) is not None
    wait_for(package, placed, "order placed", 120)
    number = wait_for(package, lambda tree: next((m.group(0) for n in tree for a in ("text", "content-desc") if (m := ORDER_NUMBER.search(n.get(a, "")))), None), "order number", 30)
    print(f"Order placed with number {number}", flush=True)
    time.sleep(3)
    # Dark, Kazakh and English captures of this screen come from an earlier run; toggling here stopped the emulator.
    capture_png(output.with_name(output.stem + "-4-placed" + output.suffix))

    # Home, then restart: the order is still there exactly once. This comes before opening the order screen so that the
    # persistence evidence exists even if the emulator is lost later.
    tap(labelled(nodes(package), {"На главную"}))
    wait_for(package, lambda tree: labelled(tree, HOME_LABELS["client"]) is not None and labelled(tree, {"Заказ оформлен!"}) is None, "Client Home", 60)
    restart(package)
    wait_for(package, lambda tree: labelled(tree, {"Заказы"}), "navigation after restart", 90)
    tap(labelled(nodes(package), {"Заказы"}))
    wait_for(package, lambda tree: containing(tree, number), "the new order in the list after restart", 90)
    time.sleep(2)
    capture_png(output.with_name(output.stem + "-6-orders-after-restart" + output.suffix))
    count = sum(1 for n in nodes(package) if number in (n.get("text", "") + n.get("content-desc", "")))
    if count != 1:
        raise RuntimeError(f"Order {number} is listed {count} times")
    print("DEV checkout: order created once, shown after restart", flush=True)

    # the existing order screen opened from the list
    tap(containing(nodes(package), number))
    wait_for(package, lambda tree: containing(tree, "Ожидает подтверждения"), "existing order screen", 60)
    time.sleep(2)
    capture_png(output.with_name(output.stem + "-5-order" + output.suffix))
    print("DEV checkout: existing order screen opened", flush=True)
    return


def capture_client_guest(package, output):
    try:
        _capture_client_guest_inner(package, output)
    except RuntimeError:
        # No sign-in happened in this mode, so a diagnostic screenshot + label dump cannot leak an OTP.
        try:
            capture_png(output.with_name(output.stem + "-diagnostic" + output.suffix))
            label_dump(package)
        except Exception:
            pass
        raise


def scroll_home(package, shot, name, screens=9):
    """Captures the rest of the open Home, screen by screen, until a swipe no longer moves it."""
    def visible():
        return [(n.get("text", ""), n.get("content-desc", ""), n.get("bounds", "")) for n in nodes(package)]

    previous = visible()
    for number in range(2, screens + 1):
        adb("shell", "input", "swipe", "540", "1700", "540", "700", "600")
        time.sleep(2)
        current = visible()
        if current == previous:
            return
        previous = current
        shot(f"{name}-{number}")


def _capture_client_guest_inner(package, output):
    """Guest Mode on a fresh install: no sign-in at all — public home/catalog/details, the order guard
    sheet (cancelled, nothing submitted), the guest profile invitation and the sign-in form on demand."""
    def shot(name):
        time.sleep(3)
        capture_png(output.with_name(f"{output.stem}-{name}{output.suffix}"))

    def tap_text(fragment, description, seconds=90):
        tap(wait_for(package, lambda tree: tightest(tree, fragment), description, seconds))

    adb("shell", "cmd", "uimode", "night", "no")
    # The app locale is set before launch in capture() (setting it after the process starts is ignored:
    # run 49089405068 showed the welcome carousel in English). Accept either language here as a safety net.
    # Fresh installs first meet the welcome carousel (once per install): walk through it if present.
    # Wait for something renderable first: an empty early dump must not break the loop before the app draws.
    wait_for(
        package,
        lambda tree: welcome_shown(tree) or labelled(tree, {"Главная", "Home"}) is not None,
        "welcome carousel or guest shell",
        220,
    )
    for _welcome_step in range(4):
        nxt = labelled(nodes(package), {"Продолжить", "Continue"})
        if nxt is None:
            break
        time.sleep(2)
        shot(f"welcome-{_welcome_step + 1}")  # CL-HS-025: the carousel shows once per install
        tap(nxt)
        time.sleep(2)
    wait_for(package, lambda tree: labelled(tree, {"Главная"}) is not None and labelled(tree, {"Профиль"}) is not None, "guest shell navigation", 220)
    time.sleep(8)  # public home content loads from the API (free tier may need to wake first)
    shot("home")
    scroll_home(package, shot, "home")
    tap(wait_for(package, lambda tree: labelled(tree, CLIENT_SERVICES_TAB), "Services tab", 60))
    wait_for(package, lambda tree: labelled(tree, {"Сантехника"}), "guest Services tab", 160)
    time.sleep(4)
    shot("services-hub")
    open_client_catalog(package)  # since V3.1 the tab is a hub, the search field is one tap further
    time.sleep(4)
    shot("catalog")
    # The catalog opens on categories; the concrete services appear after the category chip/card tap.
    tap_text("Сантехника", "plumbing category", 60)
    time.sleep(3)
    tap_text("Установка смесителя", "seeded faucet service card", 90)
    wait_for(package, lambda tree: labelled(tree, ORDER_BUTTON), "guest service details", 120)
    time.sleep(6)
    shot("details")
    tap(wait_for(package, lambda tree: labelled(tree, ORDER_BUTTON), "order button as guest", 60))
    wait_for(package, lambda tree: containing(tree, "Войдите, чтобы оформить заказ"), "auth guard sheet", 60)
    time.sleep(2)
    shot("guard-order")
    tap_text("Не сейчас", "guard not-now button", 60)
    wait_for(package, lambda tree: labelled(tree, ORDER_BUTTON), "service details after guard cancel", 60)
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    time.sleep(2)
    tap_text("Профиль", "Profile tab")
    wait_for(package, lambda tree: containing(tree, "Войдите в аккаунт"), "guest profile", 90)
    time.sleep(3)
    shot("profile")
    tap_text("Войти или зарегистрироваться", "guest login button", 60)
    wait_for(package, lambda tree: editable(tree), "phone sign-in form", 60)
    time.sleep(2)
    shot("signin")
    adb("shell", "cmd", "uimode", "night", "yes")
    time.sleep(3)
    shot("signin-dark")
    # Home in the dark theme comes last: the emulator's software renderer is at its weakest after a theme change.
    # A restart lands on the top of Home whatever the sign-in form and keyboard left open (the carousel is once per install).
    adb("shell", "am", "force-stop", package)
    adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
    wait_for(package, lambda tree: labelled(tree, {"Главная"}), "guest Home after restart", 220)
    time.sleep(8)
    shot("home-dark")
    scroll_home(package, shot, "home-dark")
    print("Guest Mode captured (whole home, catalog, details, order guard, guest profile, sign-in)", flush=True)


CHAIN_STEPS = {**dev_cross_app.STEPS, **dev_beauty_chain.STEPS, **dev_estimate_chain.STEPS, **dev_pro_time_off.STEPS, **dev_dispute_chain.STEPS, **dev_offline.STEPS, **dev_pro_accounts.STEPS, **dev_pro_order_states.STEPS, **dev_pro_finish.STEPS, **dev_pro_today.STEPS, **dev_client_states.STEPS, **dev_control_states.STEPS}
# Steps that sign in another synthetic account than the role's fixture.
STEP_ACCOUNTS = {**dev_pro_accounts.ACCOUNTS, **dev_client_states.ACCOUNTS}


def run_chain_step(step, package, output, number):
    """One cross-app step (dev_cross_app) with its screenshots; failures leave a labelled screen behind."""
    def shot(name):
        time.sleep(2)
        capture_png(output.with_name(f"{output.stem}-chain-{name}{output.suffix}"))

    try:
        step({**globals(), "splash_output": output.with_name(f"{output.stem}-chain-splash{output.suffix}")}, package, number, shot)
    except RuntimeError:
        label_dump(package)
        shot("failure")
        raise


def capture(role, apk, output, verify_favorites=False, verify_catalog=False, verify_details=False, verify_checkout=False, verify_orders=False, verify_city=False, verify_pay=False, verify_pro=False, verify_business=False, verify_new_screens=False, verify_pro_lifecycle=False, verify_guest=False, business_locale=None, verify_notification_settings=False, verify_control=False, verify_control_sections=False, client_tour=None, order_number=None, chain_step=None, control_nested=False):
    otp = os.environ.pop("DEV_TEST_LOGIN_CODE", "")
    if not verify_guest and not re.fullmatch(r"[0-9]{6}", otp):
        raise RuntimeError("Configure DEV_TEST_LOGIN_CODE on the protected dev environment")

    package = f"kz.zangar.zangar_{role}"
    adb("wait-for-device")
    adb("install", "-r", str(apk), timeout=120)
    adb("shell", "pm", "clear", package)
    try:
        adb("logcat", "-c")  # only this run's lines in the failure diagnostics
    except RuntimeError:
        pass
    otp_entered = False
    verify_device = os.environ.get("VERIFY_DEVICE") == "true"
    try:
        # Granted before the first launch so the post-sign-in notification dialog never appears: declining it was followed by the
        # emulator disappearing from adb in several runs (51061451302, 51074403397, 51145087085).
        if not verify_device:
            adb("shell", "pm", "grant", package, "android.permission.POST_NOTIFICATIONS")
    except RuntimeError:
        pass  # the app does not declare it (older Android): nothing to grant
    if verify_guest:
        # Before first launch: set-app-locales after the process starts is ignored (run 49089405068
        # showed the welcome carousel in English and every Russian wait timed out).
        adb("shell", "cmd", "locale", "set-app-locales", package, "--locales", "ru-RU")
    adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
    if verify_guest:
        try:
            capture_client_guest(package, output.with_name(output.stem.replace("-home", "-guest") + output.suffix))
            return
        finally:
            for cleanup in (("shell", "cmd", "uimode", "night", "auto"), ("shell", "pm", "clear", package)):
                try:
                    adb(*cleanup)
                except Exception as error:
                    print(f"cleanup skipped: {error}", flush=True)
    code_labels = GET_CODE | {"Continue", "Продолжить", "Жалғастыру"} if role in ("business", "pro") else GET_CODE
    try:
        if role == "client":
            # Fresh installs meet the welcome carousel before the phone form (once per install; pm clear
            # resets it). Walk through it when present; harmless when the phone form is already up.
            wait_for(
                package,
                lambda tree: form(tree, code_labels) is not None
                or welcome_shown(tree),
                "phone form or welcome carousel",
                120,
            )
            for _welcome_step in range(4):
                nxt = labelled(nodes(package), {"Продолжить", "Continue"})
                if nxt is None:
                    break
                tap(nxt)
                time.sleep(2)
            # Guest Mode: after the carousel the app lands on the guest shell, not the phone form.
            # Reach sign-in through the guest profile invitation, like a real guest would.
            if form(nodes(package), code_labels) is None:
                tap(wait_for(package, lambda tree: labelled(tree, {"Профиль", "Profile"}), "guest profile tab", 90))
                time.sleep(2)
                tap(wait_for(
                    package,
                    lambda tree: labelled(tree, {"Войти или зарегистрироваться", "Sign in or register"}),
                    "guest login button",
                    90,
                ))
                time.sleep(2)
        field, _ = wait_for(package, lambda tree: form(tree, code_labels), "phone form")
        if role == "pro" and verify_pro:  # the empty phone form (PR-HS-002): no number and no code yet
            capture_png(output.with_name(output.stem.replace("-home", "-phone") + output.suffix))
        tap(field)
        time.sleep(1)
        phone = STEP_ACCOUNTS.get(chain_step) or FIXTURE_NUMBERS[role]
        # The shared field already shows +7; typed digits (unlike a paste) are not stripped of a leading country code,
        # so a full number would overflow its 10 national digits. Type the national part only.
        enter(phone.removeprefix("+7"))
        try:
            wait_for(package, lambda tree: phone_is_entered(tree, phone), "phone input", 30)
        except RuntimeError as error:
            # Synthetic fixture phone only (never the OTP): show what the field actually holds.
            seen = editable(nodes(package))
            raise RuntimeError(f"{error}; field text={None if seen is None else seen.get('text')!r}") from error
        # The phone field handles keyboard submission too. Prefer it while focused.
        adb("shell", "input", "keyevent", "KEYCODE_ENTER")
        time.sleep(2)
        if form(nodes(package), code_labels) is not None:
            hide_keyboard()
            _, submit = wait_for(package, lambda tree: form(tree, code_labels), "phone submit")
            tap(submit)
        print("Phone request submitted", flush=True)

        try:
            if role in ("business", "pro"):
                titles = {"Enter the code", "Введите код", "Кодты енгізіңіз",
                          "Confirm your number", "Подтвердите номер", "Нөмірді растаңыз"}  # the second row: APKs before V3.1
                if role == "pro":
                    titles = {"Confirm your phone number", "Подтвердите номер телефона", "Телефон нөміріңізді растаңыз"}
                marker = titles if role == "business" else {"Confirm", "Подтвердить", "Растау"} | titles
                # The 6-cell code screens of Pro and Business keep their input in a transparent, autofocused field;
                # the title is the signal, no tap is needed.
                wait_for(package, lambda tree: labelled(tree, marker) is not None
                         or (role == "business" and business_code_title(screenshot())), f"{role.title()} OTP form")
            else:
                submit_x, submit_y = wait_for_challenge()
        except RuntimeError:
            # No OTP has been entered here.
            capture_png(Path("dev-login-diagnostics") / f"{role}-before-code-entry.png")
            raise
        # Both OTP implementations autofocus the field. Never capture screen pixels while the OTP is visible.
        otp_entered = True
        enter(otp)
        if role == "business":
            adb("shell", "input", "keyevent", "KEYCODE_ENTER")
        elif role == "pro":
            # Pro's 6-cell code screen (design ref 2): submit with its Confirm button when it is still shown
            # (the field may already have submitted itself on the sixth digit).
            confirm = labelled(nodes(package), {"Confirm", "Подтвердить", "Растау"})
            if confirm is not None:
                tap(confirm)
        else:
            # Client's button is enabled only once the whole code is in (#1608), and may have moved with the
            # keyboard: tap it where it is now. The tree stays in memory; nothing of it is printed or saved.
            confirm = labelled(nodes(package), {"Continue", "Продолжить", "Жалғастыру"}) if role == "client" else None
            if confirm is not None:
                tap(confirm)
            else:
                adb("shell", "input", "tap", str(submit_x), str(submit_y))
        print("SMS challenge submitted", flush=True)
        wait_for_signed_in(package, role)
        if role in ("client", "pro"):
            # The pre-OTP OCR expects English. Switch only after the signed-in screen is visible.
            adb("shell", "cmd", "locale", "set-app-locales", package, "--locales", "ru-RU")
            home = {"Главная"} if role == "client" else PRO_HOME_TAB - {"Today", "Бүгін"}
            wait_for(
                package,
                lambda tree: labelled(tree, dev_pro_accounts.UNLINKED_TITLES | dev_client_states.REGISTRATION) is not None
                or (labelled(tree, home) is not None and labelled(tree, {"Профиль"}) is not None),
                "Russian navigation",
            )
        if role == "business" and business_locale:
            # Same post-sign-in switch for RU/KK Business captures: sign-in stays on the known-good
            # emulator locale, then the shell re-renders in the target language for the whole tour.
            locale_code, orders_label = BUSINESS_LOCALES[business_locale]
            adb("shell", "cmd", "locale", "set-app-locales", package, "--locales", locale_code)
            wait_for(
                package,
                lambda tree: labelled(tree, {orders_label}) is not None,
                f"Business {business_locale} navigation",
                120,
            )

        if verify_device:
            verify_device_entry(role, package, output)
            return

        if verify_pro_lifecycle:
            capture_pro_lifecycle(package, output, order_number)
            return

        if chain_step:
            run_chain_step(CHAIN_STEPS[chain_step][1], package, output, order_number)
            return

        if control_nested:
            dev_control_tour.run(sys.modules[__name__], package, output)
            return

        if verify_control_sections:
            capture_control_sections(package, output)
            return

        if verify_control:
            capture_control_screens(package, output)
            return

        if verify_notification_settings:
            capture_notification_settings(role, package, output)
            return

        if verify_pro:
            enable_screen_lock()
            capture_pro_screens(package, output)
            return

        if role == "business" and verify_new_screens:
            capture_business_extra(package, output)
            return

        if verify_business:
            capture_business_screens(package, output)
            return

        if verify_city:
            capture_client_city(package, output.with_name(output.stem.replace("-home", "-city") + output.suffix))
            return

        if verify_catalog:
            adb("shell", "cmd", "uimode", "night", "no")
            capture_client_catalog(package, output.with_name(output.stem.replace("-home", "-catalog") + output.suffix))
            return

        if verify_orders:
            capture_client_orders(package, output.with_name(output.stem.replace("-home", "-orders") + output.suffix), verify_pay=verify_pay)
            return

        if client_tour in ("photo", "recovery"):
            import dev_client_photo

            dev_client_photo.run(sys.modules[__name__], package, output, recovery=client_tour == "recovery")
        elif client_tour:
            import dev_client_tour

            dev_client_tour.run(sys.modules[__name__], package, output, client_tour)
        if verify_new_screens:
            # screen() in the sweep replaces "-home" itself; passing the home output keeps every name distinct.
            capture_client_new_screens(package, output)
            return

        if verify_checkout:
            capture_client_checkout(package, output.with_name(output.stem.replace("-home", "-checkout") + output.suffix))
            return

        if verify_details:
            adb("shell", "cmd", "uimode", "night", "no")
            time.sleep(10)  # Home loads its featured cards from the API
            capture_client_details(package, output.with_name(output.stem.replace("-home", "-details") + output.suffix))
            return

        if role == "client":
            # The shell may restore the last opened tab (run 53075664600 pictured Profile as «client-home»).
            tap(wait_for(package, lambda tree: labelled(tree, {"Главная"}), "Home tab", 60))
        time.sleep(10)  # the Home content comes from the API and the cover images from storage: let them load before the picture
        capture_png(output)
        # Same screen in the dark system theme (the app follows the system setting by default).
        adb("shell", "cmd", "uimode", "night", "yes")
        time.sleep(5)
        capture_png(output.with_name(output.stem + "-dark" + output.suffix))
        if role == "client" and verify_favorites:
            verify_client_favorites(package)
    except Exception as error:
        # Before the OTP was typed nothing secret can be in the log or on screen; afterwards nothing is dumped.
        if not otp_entered and not verify_guest:
            dump_failure_diagnostics(role, package, error)
        raise
    finally:
        # Cleanup must never hide the real failure (a dead emulator would raise here instead).
        for cleanup in (("shell", "cmd", "uimode", "night", "auto"), ("shell", "pm", "clear", package)):
            try:
                adb(*cleanup)
            except Exception as error:
                print(f"cleanup skipped: {error}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("role", choices=FIXTURE_NUMBERS)
    parser.add_argument("apk", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--verify-favorites", action="store_true")
    parser.add_argument("--verify-catalog", action="store_true")
    parser.add_argument("--verify-details", action="store_true")
    parser.add_argument("--verify-checkout", action="store_true")
    parser.add_argument("--verify-orders", action="store_true")
    parser.add_argument("--verify-city", action="store_true")
    parser.add_argument("--verify-pay", action="store_true", help="With --verify-orders: confirm completion and report a direct payment for the unreviewed completed fixture order (awaits business confirmation)")
    parser.add_argument("--verify-pro", action="store_true", help="Pro role: capture dashboard/orders/schedule/profile, order details and reviews in light and dark themes")
    parser.add_argument("--verify-business", action="store_true", help="Business role: capture orders, an order detail with history, and the disputes list")
    parser.add_argument("--business-locale", choices=sorted(BUSINESS_LOCALES), help="Business role: switch the signed-in shell to this locale before capturing (default keeps the emulator locale)")
    parser.add_argument("--verify-new-screens", action="store_true", help="Client: search, favorites, security hub and dispute thread; Business: the further V3.1 screens")
    parser.add_argument("--verify-guest", action="store_true", help="Client role, no sign-in: guest home/catalog/details, order guard sheet, guest profile and sign-in form")
    parser.add_argument("--verify-pro-lifecycle", action="store_true", help="Pro role E2E: drive the first fixture job through accept/depart/arrive/start/complete in the real app")
    parser.add_argument("--control-nested", action="store_true", help="Control role: capture cards, tabs and panels inside the sections (read only)")
    parser.add_argument("--verify-control-sections", action="store_true", help="Control role: capture every drawer section and the platform settings screens in light and dark themes (read only)")
    parser.add_argument("--verify-control", action="store_true", help="Control role: capture the dashboard insights, the event center and the orders list (read only)")
    parser.add_argument("--verify-notification-settings", action="store_true", help="Any role: open the notification settings screen and capture it in light and dark themes")
    parser.add_argument("--client-tour", choices=("services", "home", "orders", "profile", "settings", "account", "sessions", "support", "photo", "recovery", "beauty", "beauty-book"), help="Client role: read-only sweep of the whole Home, or of the order, profile or settings screens; photo uploads and removes a profile photo")
    parser.add_argument("--chain-step", choices=tuple(CHAIN_STEPS), help="Cross-app step on the ORDER_NUMBER order or visit (dev_cross_app, dev_beauty_chain)")
    args = parser.parse_args()
    # Taken from the environment so a dispatch input never becomes part of a shell command line.
    number = os.environ.get("ORDER_NUMBER", "").strip() or None
    if number or (args.chain_step and CHAIN_STEPS[args.chain_step][2]):
        number = dev_cross_app.order_number(number)
    if args.chain_step and args.role != CHAIN_STEPS[args.chain_step][0]:
        parser.error(f"--chain-step {args.chain_step} needs the {CHAIN_STEPS[args.chain_step][0]} role")
    if args.client_tour and (args.role != "client" or args.verify_guest or args.verify_new_screens or args.verify_checkout or args.verify_catalog):
        parser.error("--client-tour requires the Client role and a separate capture")
    if args.verify_business and (args.role != "business" or args.verify_favorites or args.verify_catalog or args.verify_details or args.verify_checkout or args.verify_orders or args.verify_city or args.verify_pay or args.verify_pro or args.verify_pro_lifecycle or args.verify_new_screens):
        parser.error("--verify-business requires the Business role and a separate capture")
    if args.business_locale and args.role != "business":
        parser.error("--business-locale requires the Business role")
    if args.verify_pro_lifecycle and (args.role != "pro" or args.verify_favorites or args.verify_catalog or args.verify_details or args.verify_checkout or args.verify_orders or args.verify_city or args.verify_pay or args.verify_business or args.verify_pro or args.verify_new_screens):
        parser.error("--verify-pro-lifecycle requires the Pro role and a separate capture")
    if args.verify_pro and (args.role != "pro" or args.verify_favorites or args.verify_catalog or args.verify_details or args.verify_checkout or args.verify_orders or args.verify_city or args.verify_pay or args.verify_business or args.verify_pro_lifecycle or args.verify_new_screens):
        parser.error("--verify-pro requires the Pro role and a separate capture")
    if args.verify_orders and (args.role != "client" or args.verify_favorites or args.verify_catalog or args.verify_details or args.verify_checkout):
        parser.error("--verify-orders requires the Client role and a separate capture")
    if args.verify_city and (args.role != "client" or args.verify_favorites or args.verify_catalog or args.verify_details or args.verify_checkout or args.verify_orders or args.verify_pay):
        parser.error("--verify-city requires the Client role and a separate capture")
    if args.verify_pay and (args.role != "client" or not args.verify_orders):
        parser.error("--verify-pay requires --verify-orders on the Client role")
    if args.verify_checkout and (args.role != "client" or args.verify_favorites or args.verify_catalog or args.verify_details):
        parser.error("--verify-checkout requires the Client role and a separate capture")
    if args.verify_details and (args.role != "client" or args.verify_favorites or args.verify_catalog):
        parser.error("--verify-details requires the Client role and a separate capture")
    if args.verify_catalog and (args.role != "client" or args.verify_favorites):
        parser.error("--verify-catalog requires the Client role and a separate capture from favorites")
    if args.verify_guest and (args.role != "client" or args.verify_favorites or args.verify_catalog or args.verify_details or args.verify_checkout or args.verify_orders or args.verify_city or args.verify_pay or args.verify_pro or args.verify_business or args.verify_pro_lifecycle or args.verify_new_screens):
        parser.error("--verify-guest requires the Client role and a separate capture")
    if args.verify_new_screens and (args.role not in ("client", "business") or args.verify_favorites or args.verify_catalog or args.verify_details or args.verify_checkout or args.verify_orders or args.verify_city or args.verify_pay or args.verify_pro or args.verify_business or args.verify_pro_lifecycle or args.verify_guest):
        parser.error("--verify-new-screens requires the Client or Business role and a separate capture")
    try:
        capture(args.role, args.apk, args.output, verify_favorites=args.verify_favorites, verify_catalog=args.verify_catalog, verify_details=args.verify_details, verify_checkout=args.verify_checkout, verify_orders=args.verify_orders, verify_city=args.verify_city, verify_pay=args.verify_pay, verify_pro=args.verify_pro, verify_business=args.verify_business, verify_new_screens=args.verify_new_screens, verify_pro_lifecycle=args.verify_pro_lifecycle, verify_guest=args.verify_guest, business_locale=args.business_locale, verify_notification_settings=args.verify_notification_settings, verify_control=args.verify_control, verify_control_sections=args.verify_control_sections, client_tour=args.client_tour, order_number=number, chain_step=args.chain_step, control_nested=args.control_nested)
    except RuntimeError as error:
        raise SystemExit(str(error)) from None
    except (ValueError, subprocess.TimeoutExpired):
        # A subprocess error can hold command details. Never print it.
        raise SystemExit("Could not complete Android device capture") from None
