"""Pro «Сегодня» through an accepted order on DEV (frames 127:202325, 202365, 202410), then the on-site screens.

This one changes the fixture: the specialist departs and arrives, as ZANGAR-HOME-SERVICES set it up for (2027-01-02).
The on-site captures of dev_pro_finish follow, then the company's working hours, and the route map last.
"""
import time
from types import SimpleNamespace

import dev_pro_finish as finish
import dev_pro_job_tour as tour
import dev_pro_order_states as states
from dev_pro_tour import SCHEDULE, _back_to_tabs

MAP_ORDER = "Z-100227"
STAGES = (("Выезжаю", "today-enroute"), ("Я на месте", "today-arrived"))


def _slide(walker, package, label):
    node = walker.wait_for(package, lambda tree: walker.labelled(tree, {label}), f"the «{label}» slide", 60)
    walker.pro_slide(package, node)
    time.sleep(8)
    walker.dismiss_notification_permission()


def today(walker, package, screen):
    walker.capture_png(screen("today-accepted"))
    for label, name in STAGES:
        _slide(walker, package, label)
        walker.capture_png(screen(name))


def schedule(walker, package, screen):
    walker._tap_tab(package, {SCHEDULE}, None, "Pro schedule", 60)
    time.sleep(5)
    walker.capture_png(screen("schedule-day"))
    def notice(tree):
        return walker._any_node_contains(tree, "График задаёт компания")

    walker._swipe_until_found(package, notice, "the company hours notice")
    time.sleep(3)  # a tap while the list still moves lands on a row above
    walker.tap(walker.wait_for(package, notice, "the company hours notice", 30))
    time.sleep(5)
    walker.capture_png(screen("company-hours"))
    _back_to_tabs(walker, package)


def route_map(walker, package, screen):
    states._open(walker, package, MAP_ORDER)
    tour._step(walker, package, tour.ADDRESS)
    walker.capture_png(screen("job-map"))


def run(ui, package, number, shot):
    time.sleep(8)
    folder = ui["splash_output"].parent
    walker = SimpleNamespace(**ui)
    screen = lambda name: folder / f"pro-{name}.png"  # noqa: E731
    for name, capture in (("today", today), ("finish", None), ("schedule", schedule), ("map", route_map)):
        try:
            if capture is None:
                states._restart(walker, package)
                finish.run(ui, package, number, shot)
            else:
                capture(walker, package, screen)
            print(f"Pro today: {name} done", flush=True)
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro today: {name} skipped: {walker.redact_log_line(str(error))}", flush=True)
            shot(f"{name}-failure")


STEPS = {"pro-today": ("pro", run, False)}
