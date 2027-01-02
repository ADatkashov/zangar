"""Drive the release APKs against DEV on a disposable Android emulator."""
import importlib.util
import json
import re
import secrets
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "services/home-services/ops"))
import dev_business_onboarding as scenario  # noqa: E402
import dev_curated  # noqa: E402
import dev_device_fixtures as fixtures  # noqa: E402
import dev_smoke as smoke  # noqa: E402

spec = importlib.util.spec_from_file_location("login_capture", ROOT / "scripts/dev-login-capture.py")
ui = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ui)
BUSINESS = "kz.zangar.zangar_business"
CONTROL = "kz.zangar.zangar_control"
OUT = Path("business-onboarding-shots")
COMPANY = "DEV Emulator " + secrets.token_hex(3)
# Screen labels: V3.1 first, then the label of APKs built before it.
TITLES = {
    "representative": ("Представитель", "Регистрация представителя бизнеса"),
    "company": ("Компания", "Регистрация компании"),
    "profile": ("Профиль компании", "Информация о компании"),
    "review": ("Проверьте данные", "Проверка данных"),
    "pending": ("Заявка на проверке", "Заявка на подключение"),
    "rejected": ("Нужно исправить данные", "Заявка отклонена"),
    "active": ("Компания подключена", "Компания подключена!"),
}
OTP_TITLE = ("Введите код", "Подтвердите номер")
SUBMIT = ("Отправить на проверку", "Отправить заявку")


def launch(package):
    ui.adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")


def text_node(tree, text, *, partial=False, editable=False):
    texts = (text,) if isinstance(text, str) else text
    for node in tree:
        if editable and node.get("class") != "android.widget.EditText":
            continue
        for label in (node.get("text", ""), node.get("content-desc", ""), node.get("hint", "")):
            if any(t in label if partial else t in label.splitlines() for t in texts):
                return node
    return None


def wait_text(package, text, seconds=75):
    # Alternative headings match whole lines: «Компания» is also a part of other titles.
    return ui.wait_for(package, lambda tree: text_node(tree, text, partial=isinstance(text, str)), "expected screen", seconds)


def seek(package, text, *, editable=False, scroll=True):
    for _ in range(12 if scroll else 3):
        tree = ui.nodes(package)
        node = text_node(tree, text, partial=True, editable=editable)
        if node is None and editable:
            marker = text_node(tree, text, partial=True)
            editors = [item for item in tree if item.get("class") == "android.widget.EditText"]
            if marker is not None and editors:
                def y_center(item):
                    _, top, _, bottom = map(int, re.findall(r"\d+", item.get("bounds", "")))
                    return (top + bottom) / 2
                nearest = min(editors, key=lambda item: abs(y_center(item) - y_center(marker)))
                if abs(y_center(nearest) - y_center(marker)) < 120:
                    node = nearest
            # Some Flutter InputDecoration labels are painted without a label on the
            # Android editable node. Fall back to the documented field order, only
            # on the relevant form and only before changing the scroll position.
            forms = (
                ("Регистрация представителя", ("Имя", "Фамилия")),
                ("Регистрация компании", ("БИН", "Официальное название")),
                ("Информация о компании", ("Коммерческое название", "Описание компании", "Адрес", "Контактный телефон")),
                ("Представитель", ("Фамилия", "Имя")),
                ("Компания", ("БИН", "Официальное название")),
                ("Профиль компании", ("Название для клиентов", "Адрес", "Телефон", "WhatsApp", "Описание")),
                ("Отклонить", ("Причина отклонения", "Исправления")),
            )
            if (node is None and package == BUSINESS and text == "Описание"
                    and editors and text_node(tree, "Продолжить") is not None):
                # V3.1 puts the multiline description last; its heading may sit far above the field's centre.
                node = editors[-1]
            if (node is None and package == BUSINESS and text == "Контактный телефон"
                    and len(editors) >= 2 and text_node(tree, "Продолжить") is not None):
                # The end of the profile always contains phone, optional WhatsApp,
                # then Continue. Its heading may have scrolled out of the viewport.
                node = editors[-2]
            if node is None:
                for heading, fields in forms:
                    if text in fields and text_node(tree, heading, partial=True) is not None:
                        index = fields.index(text)
                        if len(editors) > index:
                            node = editors[index]
                        break
        if node is not None and node.get("enabled") != "false":
            return node
        if scroll:
            ui.adb("shell", "input", "swipe", "600", "1650", "600", "800", "350")
        time.sleep(.6)
    raise RuntimeError(f"Could not find a required field or action ({text})")


def tap_text(package, text, *, scroll=True):
    ui.tap(seek(package, text, scroll=scroll))


def type_field(package, label, value, *, replace=False):
    if not re.fullmatch(r"[A-Za-z0-9 +.-]+", value):
        raise ValueError("Only ASCII synthetic fixture values may be entered")
    ui.tap(seek(package, label, editable=True))
    if replace:
        ui.adb("shell", "input", "keycombination", "113", "29")
    ui.adb("shell", "input", "text", value.replace(" ", "%s"))
    ui.hide_keyboard()


def shot(number, name, title):
    for mode, night in (("light", "no"), ("dark", "yes")):
        ui.adb("shell", "cmd", "uimode", "night", night)
        wait_text(BUSINESS, title, seconds=20)
        ui.capture_png(OUT / f"{number:02}-{name}-{mode}.png")
    ui.adb("shell", "cmd", "uimode", "night", "no")
    wait_text(BUSINESS, title, seconds=20)
    print(f"Captured Android screen {number}: {name} (light and dark)", flush=True)


def screen_text(png):
    """What OCR reads on a screenshot, or nothing."""
    try:
        ocr = subprocess.run(["tesseract", "stdin", "stdout", "-l", "rus+eng", "--psm", "11"],
                             input=png, capture_output=True, timeout=45, check=False)
    except subprocess.TimeoutExpired:
        return ""
    return "" if ocr.returncode else ocr.stdout.decode(errors="replace")


def business_code_title(png):
    """True when OCR reads the title of Business's code screen: uiautomator times out there, so the tree never
    shows it. The code field is still empty at this point."""
    return "Введите код" in screen_text(png)


def diagnose_registration():
    """Why the first registration step was not found. The picture is kept only when OCR positively reads that step
    and not the code screen, so a typed code can never be in it."""
    nodes = len(ui.nodes(BUSINESS))
    png = ui.screenshot()
    text = screen_text(png)
    step, code = "Представитель" in text, "Введите код" in text
    # Fixed app captions only, as yes/no: nothing read from the screen is printed.
    seen = [key for key, caption in (("sign-in", "Номер телефона"), ("load failed", "Не удалось"),
                                     ("retry", "Повторить"), ("offline", "Нет соединения"),
                                     ("application", "Заявка")) if caption in text]
    print(f"Registration not found: tree nodes={nodes}, step title read={step}, code title read={code}, "
          f"also read={seen}", flush=True)
    if step and not code:
        OUT.mkdir(parents=True, exist_ok=True)
        (OUT / "failure-representative.png").write_bytes(png)


def login(package, phone, *, capture=False):
    button_labels = {"Продолжить", "Continue", "Получить код", "Get code"}
    field, _ = ui.wait_for(package, lambda tree: ui.form(tree, button_labels), "phone form")
    if capture:
        shot(2, "sign-in", "Вход в бизнес-аккаунт")
    ui.tap(field)
    # Business's shared phone field already shows +7, and typed digits are not stripped of it: type the rest only.
    ui.enter(phone.removeprefix("+7") if package == BUSINESS else phone)
    ui.adb("shell", "input", "keyevent", "KEYCODE_ENTER")
    time.sleep(2)
    if ui.form(ui.nodes(package), button_labels):
        ui.hide_keyboard()
        tap_text(package, ("Получить код", "Продолжить") if package == BUSINESS else "Получить код")
    # The persistent fixture operator is on the test-number allowlist: its code is the configured one (never printed).
    code = fixtures.render_var("ZANGAR_OTP_TEST_CODE") if phone == fixtures.CONTROL_PHONE else smoke.kc.sms_code(phone)
    if package == BUSINESS:
        # The field is transparent and autofocused, so there is nothing to tap. No screenshot of this screen is kept.
        ui.wait_for(package, lambda tree: text_node(tree, OTP_TITLE) is not None
                    or business_code_title(ui.screenshot()), "OTP form")
    else:
        ui.tap(ui.wait_for(package, ui.editable, "OTP input"))
    ui.enter(code)
    ui.adb("shell", "input", "keyevent", "KEYCODE_ENTER")
    time.sleep(2)
    if ui.editable(ui.nodes(package)) is not None:
        title = OTP_TITLE if package == BUSINESS else "Confirm"
        if text_node(ui.nodes(package), title, partial=True) is not None:
            ui.hide_keyboard()
            tap_text(package, ("Войти", "Подтвердить") if package == BUSINESS else "Confirm")


def record_launch():
    remote = "/data/local/tmp/zangar-business-launch.mp4"
    process = subprocess.Popen(
        ["adb", "shell", "screenrecord", "--time-limit", "5", remote],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    time.sleep(.5)
    launch(BUSINESS)
    process.wait(timeout=12)
    source = OUT / "launch.mp4"
    ui.adb("pull", remote, str(source))
    ui.adb("shell", "rm", "-f", remote)
    return source


def splash_frames():
    from PIL import Image
    from imageio_ffmpeg import get_ffmpeg_exe

    for mode, night in (("light", "no"), ("dark", "yes")):
        ui.adb("shell", "am", "force-stop", BUSINESS)
        ui.adb("shell", "cmd", "uimode", "night", night)
        source = record_launch()
        frames = OUT / "frames"
        frames.mkdir(exist_ok=True)
        subprocess.run(
            [get_ffmpeg_exe(), "-y", "-loglevel", "error", "-i", str(source), str(frames / "%04d.png")],
            check=True,
            capture_output=True,
        )
        for frame in sorted(frames.glob("*.png"), reverse=True):
            with Image.open(frame) as image:
                r, g, b = image.convert("RGB").getpixel((image.width // 6, image.height // 2))
                if b > g + 35 and r > g + 15:
                    middle = image.convert("RGB").crop((
                        image.width // 4, image.height // 4,
                        image.width * 3 // 4, image.height * 3 // 4,
                    )).resize((100, 100))
                    bright = sum(min(pixel) > 165 for pixel in middle.getdata())
                    if bright >= 50:
                        image.save(OUT / f"01-welcome-{mode}.png")
                        break
        for frame in frames.glob("*.png"):
            frame.unlink()
        source.unlink()
    ui.adb("shell", "cmd", "uimode", "night", "no")
    return len(list(OUT.glob("01-welcome-*.png"))) == 2


def add_logo():
    collection = "content://media/external/images/media"
    name = "zangar-dev-company.png"
    ui.adb("shell", "content", "insert", "--uri", collection,
           "--bind", f"_display_name:s:{name}", "--bind", "mime_type:s:image/png",
           "--bind", "relative_path:s:Pictures/")
    entries = ui.adb("shell", "content", "query", "--uri", collection,
                     "--projection", "_id:_display_name")
    match = re.search(rb"_id=(\d+), _display_name=zangar-dev-company\.png(?:\s|$)", entries)
    if match is None:
        raise RuntimeError("The synthetic photo was not indexed in Android MediaStore")
    uri = f"{collection}/{match.group(1).decode()}"
    source = ROOT / "apps/zangar_business/assets/welcome_briefcase.png"
    ui.adb("shell", "-T", "content", "write", "--uri", uri, payload=source.read_bytes())
    tap_text(BUSINESS, ("Добавить фото", "Добавить логотип"))

    def picker_entry():
        ui.adb("shell", "uiautomator", "dump", "/data/local/tmp/zangar-photo-picker.xml")
        data = ui.adb("exec-out", "cat", "/data/local/tmp/zangar-photo-picker.xml")
        return next((node for node in ElementTree.fromstring(data).iter("node")
                     if "zangar-dev-company" in str(node.attrib)
                     or "thumbnail" in node.get("resource-id", "").lower()
                     or ("photo" in node.get("content-desc", "").lower()
                         and node.get("clickable") == "true"
                         and node.get("class") not in ("android.widget.Button", "android.widget.RadioButton"))), None)

    for _ in range(12):
        try:
            node = picker_entry()
        except (ElementTree.ParseError, RuntimeError, subprocess.TimeoutExpired):
            node = None
        if node is not None:
            ui.tap(node)
            break
        time.sleep(.7)
    if node is None:
        raise RuntimeError("Synthetic logo not found in the Android photo picker")
    wait_text(BUSINESS, "Удалить")


def list_select(label, value):
    tap_text(BUSINESS, label)
    tap_text(BUSINESS, value, scroll=False)
    # The closing sheet gives focus back and reopens the keyboard, which moves the fields under the next tap.
    time.sleep(1.5)
    ui.hide_keyboard()


def registration(phone):
    try:
        wait_text(BUSINESS, TITLES["representative"])
    except RuntimeError:
        diagnose_registration()
        raise
    shot(4, "representative", TITLES["representative"])
    type_field(BUSINESS, "Фамилия", "Applicant")
    type_field(BUSINESS, "Имя", "DEV")
    tap_text(BUSINESS, "Принимаю условия")
    tap_text(BUSINESS, "Продолжить")

    wait_text(BUSINESS, TITLES["company"])
    shot(5, "company", TITLES["company"])
    type_field(BUSINESS, "БИН", scenario.fixture_identifier())
    type_field(BUSINESS, "Официальное название", COMPANY)
    list_select("Сфера деятельности", "Домашние услуги")
    tap_text(BUSINESS, "Продолжить")

    wait_text(BUSINESS, TITLES["profile"])
    redesigned = text_node(ui.nodes(BUSINESS), TITLES["profile"][0]) is not None
    shot(6, "company-profile", TITLES["profile"])
    try:
        add_logo()
    except RuntimeError:
        # Continue through the real app and DEV API even if the disposable
        # emulator's system picker cannot expose the synthetic file.
        print("Android photo picker unavailable; verifying the real logo through the DEV API", flush=True)
        token = scenario.native_sign_in(phone)["access_token"]
        scenario.upload_logo(token)
        ui.adb("shell", "am", "force-stop", BUSINESS)
        launch(BUSINESS)
        wait_text(BUSINESS, TITLES["profile"])
        wait_text(BUSINESS, "Удалить")
    # Top to bottom: the search only scrolls down. V3.1 moved the description under the contacts.
    description = "Household services for DEV testing"
    type_field(BUSINESS, "Название для клиентов" if redesigned else "Коммерческое название", COMPANY)
    if not redesigned:
        type_field(BUSINESS, "Описание компании", description)
    list_select("Город", "Алматы")
    type_field(BUSINESS, "Адрес", "Synthetic address")
    type_field(BUSINESS, "Телефон" if redesigned else "Контактный телефон", phone)
    if redesigned:
        type_field(BUSINESS, "Описание", description)
    tap_text(BUSINESS, "Продолжить")
    try:
        wait_text(BUSINESS, TITLES["review"])
    except RuntimeError:
        # Signed in and on the company form, so no code field can be in the picture: it shows which value was refused.
        OUT.mkdir(parents=True, exist_ok=True)
        ui.capture_png(OUT / "failure-review.png")
        raise
    shot(7, "review", TITLES["review"])
    tap_text(BUSINESS, SUBMIT)
    wait_text(BUSINESS, TITLES["pending"])
    shot(8, "submitted", TITLES["pending"])


def select_application():
    tap_text(CONTROL, "Справочник", scroll=False)
    tap_text(CONTROL, "Заявки компаний", scroll=False)
    tap_text(CONTROL, COMPANY)
    tap_text(CONTROL, "Начать проверку")


def rejection_button():
    def find(tree):
        buttons = [node for node in tree if node.get("clickable") == "true" and
                   text_node([node], "Отклонить") is not None]
        return buttons[-1] if buttons else None
    return ui.wait_for(CONTROL, find, "enabled rejection dialog action")


def moderate_through_control(name):
    if name == "reject":
        launch(CONTROL)
        login(CONTROL, fixtures.CONTROL_PHONE)
        select_application()
        tap_text(CONTROL, "Отклонить")
        type_field(CONTROL, "Причина отклонения", "DEV address verification")
        type_field(CONTROL, "Исправления", "Update the fixture address")
        ui.tap(rejection_button())
        wait_text(CONTROL, "Отклонено", seconds=35)
    else:
        launch(CONTROL)
        ui.adb("shell", "input", "keyevent", "KEYCODE_BACK")
        tap_text(CONTROL, COMPANY)
        tap_text(CONTROL, "Начать проверку")
        tap_text(CONTROL, "Я проверил полномочия")
        tap_text(CONTROL, "Одобрить и подключить")
        wait_text(CONTROL, "Подключено", seconds=35)


def moderate(name):
    ui_verified = True
    try:
        moderate_through_control(name)
        print(f"Control Android confirmed {name}", flush=True)
    except RuntimeError as error:
        # A Control UI failure must not prevent collecting the Business states
        # against the real API. Report and verify the decision separately.
        print(f"Control Android {name} not confirmed: {error}", flush=True)
        control = dev_curated.control_token(smoke.kc)
        rows = scenario.call("GET", scenario.CONTROL + "?page=0&size=100", control)
        row = next(item for item in rows if (item["company"] or {}).get("officialName") == COMPANY)
        endpoint = f"{scenario.CONTROL}/{row['id']}/decision"
        payload = {"submissionId": row["submissionId"]}
        expected = "REJECTED" if name == "reject" else "ACTIVE"
        if row["status"] == "SUBMITTED":
            row = scenario.call("POST", endpoint, control, {**payload, "action": "START"})
        if row["status"] == "UNDER_REVIEW":
            choice = ({"action": "REJECT", "reason": "DEV address verification",
                       "corrections": ["Update the fixture address"]} if name == "reject"
                      else {"action": "APPROVE", "authorityVerified": True})
            row = scenario.call("POST", endpoint, control, {**payload, **choice})
        assert row["status"] == expected, "Control API did not confirm the expected decision"
        ui_verified = False
    ui.adb("shell", "am", "force-stop", BUSINESS)
    launch(BUSINESS)
    return ui_verified


def main():
    kc = smoke.kc
    assert kc.REALM == "zangar-dev"
    smoke.ds._install_header_and_tolerant_admin()
    phone = kc.new_phone()
    assert not kc.users_by_phone(phone)
    dev_curated.control_token(kc)   # fail early unless the granted DEV Control fixture account can sign in
    OUT.mkdir(exist_ok=True)
    try:
        for package, apk in ((BUSINESS, sys.argv[1]), (CONTROL, sys.argv[2])):
            ui.adb("install", "-r", apk, timeout=120)
            ui.adb("shell", "pm", "clear", package)
            ui.adb("shell", "cmd", "locale", "set-app-locales", package, "--locales", "ru-RU")
        welcome_captured = splash_frames()
        login(BUSINESS, phone, capture=True)
        registration(phone)
        rejected_ui = moderate("reject")

        wait_text(BUSINESS, TITLES["rejected"])
        shot(9, "rejected", TITLES["rejected"])
        tap_text(BUSINESS, "Исправить данные")
        type_field(BUSINESS, "Адрес", "Corrected synthetic address", replace=True)
        tap_text(BUSINESS, "Продолжить")
        tap_text(BUSINESS, SUBMIT)
        wait_text(BUSINESS, TITLES["pending"])
        approved_ui = moderate("approve")
        wait_text(BUSINESS, TITLES["active"])
        shot(10, "active", TITLES["active"])
        tap_text(BUSINESS, ("Открыть кабинет", "Перейти в кабинет"))
        ui.wait_for(BUSINESS, lambda tree: ui.signed_in(tree, "business"), "existing Business cabinet")
        ui.adb("shell", "am", "force-stop", BUSINESS)
        launch(BUSINESS)
        wait_text(BUSINESS, TITLES["active"])
        print("DEV emulator completed the Business onboarding flow, including restart", flush=True)
        missing = []
        if not welcome_captured:
            missing.append("both transient welcome frames")
        if not (rejected_ui and approved_ui):
            missing.append("full moderation through the Android Control interface")
        if missing:
            raise RuntimeError("Android acceptance unverified: " + ", ".join(missing))
    finally:
        try:
            scenario.cleanup()
        finally:
            for package in (BUSINESS, CONTROL):
                try:
                    ui.adb("shell", "pm", "clear", package)
                except (RuntimeError, subprocess.TimeoutExpired):
                    print("Disposable emulator disconnected during local cleanup", flush=True)


def recover_synthetic_operator(run_file):
    kc = smoke.kc
    assert kc.REALM == "zangar-dev"
    smoke.ds._install_header_and_tolerant_admin()
    run = json.loads(Path(run_file).read_text())
    assert run["workflowName"] == "DEV Business Onboarding Capture"
    assert run["conclusion"] in ("failure", "cancelled")
    start = datetime.fromisoformat(run["startedAt"]).timestamp() * 1000
    end = datetime.fromisoformat(run["updatedAt"]).timestamp() * 1000
    code, users = kc.adm("GET", "/users?search=hs-device-business-control&max=100")
    assert code == 200 and isinstance(users, list) and len(users) < 100
    matches = [u for u in users
               if re.fullmatch(r"hs-device-business-control-[0-9a-f]{8}", u.get("username", ""))
               and start <= u.get("createdTimestamp", -1) <= end
               and not any(u.get(field) for field in ("firstName", "lastName", "email"))]
    assert len(matches) <= 1, "Refusing to guess which synthetic operator belongs to this run"
    for user in matches:
        status, roles = kc.adm("GET", f"/users/{user['id']}/role-mappings/realm")
        assigned = {role["name"] for role in roles}
        assert status == 200 and "control" in assigned
        assert not (assigned & (kc.PRIVILEGED_ROLES - {"control"}))
        deletion, _ = kc.adm("DELETE", f"/users/{user['id']}")
        assert deletion in (204, 404)
    print(f"Recovered {len(matches)} synthetic operator account(s) from the failed capture", flush=True)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--cleanup":
        recover_synthetic_operator(sys.argv[2])
    else:
        main()
