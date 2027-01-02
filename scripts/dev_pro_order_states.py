"""Pro screens of particular DEV fixture orders (ZANGAR-HOME-SERVICES, 2027-01-02), found by number in Orders.

The job tour reads only the first orders of a status, so a cancelled job or a particular estimate answer can be out of
its reach. Screens are only opened: nothing is sent, withdrawn or completed. A missing order is reported and skipped.
"""
import time
from types import SimpleNamespace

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


def run(ui, package, number, shot):
    time.sleep(8)
    folder = ui["splash_output"].parent
    capture(SimpleNamespace(**ui), package, lambda name: folder / f"pro-{name}.png")


STEPS = {"pro-order-states": ("pro", run, False)}
