"""Pro screens of particular DEV fixture orders (ZANGAR-HOME-SERVICES, 2027-01-02), found by number in Orders.

The job tour reads only the first orders of a status, so a cancelled job or a particular estimate answer can be out of
its reach. Screens are only opened: nothing is sent, withdrawn or completed (the upload preview is left without sending). A missing order is reported and skipped.
"""
import tempfile
import time
from pathlib import Path
from types import SimpleNamespace

import dev_client_photo as gallery
import dev_pro_job_tour as tour
from dev_pro_tour import ORDERS, _back_to_tabs

ESTIMATE = (tour.PRICE, "Открыть смету")
# screenshot name, order number, labels tapped on the job
SCREENS = (
    ("job-cancelled", "Z-100253", ()),
    ("estimate-waiting", "Z-100243", ESTIMATE),
    ("estimate-rejected", "Z-100228", ESTIMATE),
    ("job-photos", "Z-100160", (("Фото до и после", "Фото работ"),)),
    ("photo-preview", "Z-100160", (("Фото до и после", "Фото работ"), "До: фото 1")),
)


def card(number):
    """The order's card: a node with the number that is not the search field itself."""
    def match(tree):
        return next((node for node in tree if "EditText" not in node.get("class", "")
                     and any(number in line for line in tour._lines(node))), None)

    return match


def _search_field(tree):
    return next((node for node in tree if "EditText" in node.get("class", "")), None)


def _restart(walker, package):
    """A fresh start of the signed-in app: the search field and any open screen are gone."""
    walker.adb("shell", "am", "force-stop", package)
    walker.adb("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
    walker.wait_for(package, lambda tree: walker.labelled(tree, {ORDERS}), "the tabs after a restart", 180)


def _open(walker, package, number):
    walker._tap_tab(package, {ORDERS}, None, f"Pro order {number}", 30)
    walker.tap(walker.wait_for(package, _search_field, "the orders search", 60))
    time.sleep(1)
    walker.enter(number)
    time.sleep(2)
    walker.hide_keyboard()
    time.sleep(1)
    walker.tap(walker.wait_for(package, card(number), f"order {number}", 30))
    time.sleep(2)
    walker.wait_for(package, walker.pro_job_screen, f"job {number}", 60)
    time.sleep(3)  # estimates and photos load after the job itself


def capture(walker, package, screen, screens=SCREENS):
    done = []
    for index, (name, number, steps) in enumerate(screens):
        try:
            if index:
                _restart(walker, package)
            _open(walker, package, number)
            for step in steps:
                tour._step(walker, package, step)
            walker.capture_png(screen(name))
            done.append(name)
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro order states: {name} ({number}) skipped: {walker.redact_log_line(str(error))}", flush=True)
    try:
        _back_to_tabs(walker, package)
    except walker.PRO_OPTIONAL_ERRORS:
        pass
    print(f"Pro order states: captured {len(done)} ({', '.join(done)})", flush=True)
    return done


def add_button(tree):
    """The «Add (1)» button of the multi-select system picker (another package: its labels follow the system language)."""
    return next((node for node in tree
                 if any(line.startswith(("Add (", "Добавить (")) for line in tour._lines(node))), None)


def _confirm_pick(walker):
    for _ in range(10):
        node = add_button(gallery._whole_screen(walker))
        if node is not None:
            walker.tap(node)
            return
        time.sleep(2)
    raise RuntimeError("the system picker showed no «Add» button")


def upload_preview(walker, package, screen, number="Z-100160"):
    """The preview before an upload (frame 127:203272): pick a generated picture, take the screen, send nothing."""
    with tempfile.TemporaryDirectory() as folder:
        local = Path(folder) / "zangar-job.png"
        local.write_bytes(gallery.picture())
        walker.adb("push", str(local), gallery.PICTURE)
    walker.adb("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", gallery.PICTURE)
    try:
        _restart(walker, package)
        _open(walker, package, number)
        for step in (("Фото до и после", "Фото работ"), "Снять", ("Выбрать из галереи", "Галерея")):
            tour._step(walker, package, step)
        gallery._pick(walker)
        _confirm_pick(walker)
        walker.wait_for(package, lambda tree: walker.labelled(tree, {"Отправить фото"}), "the upload preview", 30)
        time.sleep(2)
        walker.capture_png(screen("photo-upload-preview"))
        print("Pro order states: captured the upload preview", flush=True)
    except walker.PRO_OPTIONAL_ERRORS as error:
        print(f"Pro order states: upload preview skipped: {walker.redact_log_line(str(error))}", flush=True)
    finally:
        walker.adb("shell", "rm", "-f", gallery.PICTURE)
        _restart(walker, package)  # drops the picked file without sending it


def run(ui, package, number, shot):
    time.sleep(8)
    folder = ui["splash_output"].parent
    walker = SimpleNamespace(**ui)
    screen = lambda name: folder / f"pro-{name}.png"  # noqa: E731
    capture(walker, package, screen)
    upload_preview(walker, package, screen)


STEPS = {"pro-order-states": ("pro", run, False)}
