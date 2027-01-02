"""Pro screens that exist only while something is typed or sent (frames 127:203097, 203122, 203207, 203228), on DEV.

Nothing reaches the server: the estimate is left unsent, and the photo is sent with the emulator's network off and the app
is stopped before the network returns. The jobs are whichever on-site ones the account has; without one a step is reported.
"""
import tempfile
import time
from pathlib import Path
from types import SimpleNamespace

import dev_client_photo as gallery
import dev_offline
import dev_pro_job_tour as tour
import dev_pro_order_states as states

LINE = ("Pipe%s40", "3", "750")  # title, quantity, unit price: «input text» takes ASCII, %s is a space


def fields(tree):
    """The text fields of the open screen or sheet, top to bottom."""
    return [node for node in tree if "EditText" in node.get("class", "")]


def _type(walker, package, index, text):
    node = walker.wait_for(package, lambda tree: (fields(tree)[index:] or [None])[0], f"text field {index}", 30)
    walker.tap(node)
    time.sleep(1)
    walker.enter(text)
    time.sleep(1)
    walker.hide_keyboard()
    time.sleep(1)


def _clear_and_type(walker, package, index, text):
    walker.tap(walker.wait_for(package, lambda tree: (fields(tree)[index:] or [None])[0], f"text field {index}", 30))
    walker.adb("shell", "input", "keyevent", "KEYCODE_MOVE_END", "KEYCODE_DEL", "KEYCODE_DEL", "KEYCODE_DEL")
    walker.enter(text)
    time.sleep(1)
    walker.hide_keyboard()
    time.sleep(1)


def _on_site_job(walker, package, steps):
    """The first on-site job on which [steps] work; the job stays open."""
    for _status in tour._jobs(walker, package, tour.ON_SITE, set()):
        try:
            for step in steps:
                tour._step(walker, package, step)
            return
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro finish: not on this job: {walker.redact_log_line(str(error))}", flush=True)
    raise RuntimeError("no on-site DEV job offers the step")


def estimate(walker, package, screen):
    _on_site_job(walker, package, (tour.PRICE, tour.PROPOSE))
    tour._step(walker, package, "Добавить позицию")
    title, quantity, price = LINE
    _type(walker, package, 0, title)
    _clear_and_type(walker, package, 1, quantity)
    _type(walker, package, 2, price)
    tour._step(walker, package, "Сохранить позицию")
    walker.tap(walker.wait_for(package, lambda tree: walker._any_node_contains(tree, "Pipe 40"), "the added line", 30))
    walker.wait_for(package, tour._first(("Изменить позицию",)), "the edit line sheet", 30)
    time.sleep(2)
    walker.capture_png(screen("estimate-edit-line"))
    walker.adb("shell", "input", "keyevent", "KEYCODE_BACK")
    time.sleep(2)
    tour._step(walker, package, "Предварительный просмотр")
    walker.wait_for(package, tour._first(("Отправить на согласование",)), "the estimate preview", 30)
    walker.capture_png(screen("estimate-preview"))


def upload(walker, package, screen):
    with tempfile.TemporaryDirectory() as folder:
        local = Path(folder) / "zangar-job.png"
        local.write_bytes(gallery.picture())
        walker.adb("push", str(local), gallery.PICTURE)
    walker.adb("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", gallery.PICTURE)
    ui = {"adb": walker.adb}
    try:
        _on_site_job(walker, package, (("Фото до и после", "Фото работ"),))
        for _ in range(3):  # a tap while the photo screen still loads is lost
            tour._step(walker, package, "Снять")
            for node in walker.nodes(package):  # run 53287280690: the taps opened no sheet
                if "Снять" in node.get("content-desc", "") + node.get("text", ""):
                    print(f"Pro finish: upload tile {node.get('bounds')} clickable={node.get('clickable')}", flush=True)
            if walker.labelled(walker.nodes(package), {"Выбрать из галереи", "Галерея"}) is not None:
                break
        walker.capture_png(screen("photo-source"))
        tour._step(walker, package, ("Выбрать из галереи", "Галерея"))
        gallery._pick(walker)
        states._confirm_pick(walker)
        send = walker.wait_for(package, tour._first(("Отправить фото",)), "the upload preview", 30)
        dev_offline._network(ui, "disable")
        walker.tap(send)
        time.sleep(1)
        walker.capture_png(screen("photo-uploading"))
        time.sleep(60)
        walker.capture_png(screen("photo-upload-failed"))
    except walker.PRO_OPTIONAL_ERRORS:
        walker.capture_png(screen("photo-upload-blocked"))  # where the pick stopped
        raise
    finally:
        walker.adb("shell", "am", "force-stop", package)  # the queued photo goes with the process
        dev_offline._network(ui, "enable")
        walker.adb("shell", "rm", "-f", gallery.PICTURE)


def run(ui, package, number, shot):
    time.sleep(8)
    folder = ui["splash_output"].parent
    walker = SimpleNamespace(**ui)
    screen = lambda name: folder / f"pro-{name}.png"  # noqa: E731
    for name, capture in (("estimate", estimate), ("upload", upload)):
        try:
            capture(walker, package, screen)
            print(f"Pro finish: captured the {name} screens", flush=True)
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro finish: {name} skipped: {walker.redact_log_line(str(error))}", flush=True)
        states._restart(walker, package)  # drops the unsent draft


STEPS = {"pro-finish": ("pro", run, False)}
