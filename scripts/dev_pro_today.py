"""Pro «Сегодня» through an accepted order on DEV (frames 127:202325, 202365, 202410), then the on-site screens.

This one changes the fixture: the specialist departs and arrives, as ZANGAR-HOME-SERVICES set it up for (2027-01-02).
The on-site captures of dev_pro_finish follow, then the company's working hours, and the route map last.
"""
import time
from types import SimpleNamespace

import dev_offline
import dev_pro_finish as finish
import dev_pro_job_tour as tour
import dev_pro_order_states as states
from dev_pro_tour import PROFILE, SCHEDULE, _back_to_tabs

MAP_ORDER = "Z-100227"
STAGES = (("Выезжаю", "today-enroute"), ("Я на месте", "today-arrived"))
ON_SITE_ACTIONS = {"Я на месте", "Начать работу", "Работа выполнена"}


def _slide(walker, package, label):
    node = walker.wait_for(package, lambda tree: walker.labelled(tree, {label}), f"the «{label}» slide", 60)
    walker.pro_slide(package, node)
    time.sleep(8)
    walker.dismiss_notification_permission()


def _accept(walker, package, screen):
    """A new assignment (frame 127:202559) is captured, then accepted. An order already under way stays as it is."""
    tree = walker.nodes(package)
    if walker.labelled(tree, ON_SITE_ACTIONS) is not None:
        raise RuntimeError("an order is already under way on «Сегодня»")
    accept = walker.labelled(tree, {"Принять", "Принять заказ"})
    if accept is None:
        return
    walker.capture_png(screen("today-new"))
    if walker.labelled(tree, walker.PRO_SLIDE_ALTERNATIVE) is not None:
        walker.pro_slide(package, accept)
    else:
        walker.tap(accept)
        time.sleep(2)
        confirm = walker.labelled(walker.nodes(package), walker.PRO_CONFIRM_LABELS)
        if confirm is not None:
            walker.tap(confirm)
    time.sleep(8)
    walker.dismiss_notification_permission()


def _allow_location(walker, package):
    for permission in ("ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION"):
        walker.adb("shell", "pm", "grant", package, f"android.permission.{permission}")


def _share(walker, package, screen):
    """Frame 127:202365 draws the sharing switched on."""
    _allow_location(walker, package)
    card = walker.wait_for(
        package, lambda tree: walker._any_node_contains(tree, "Моё местоположение"), "the location card", 30)
    walker.tap_at(card, 0.9, 0.5)  # the switch stands at the right of the card
    time.sleep(8)
    walker.capture_png(screen("today-sharing"))
    walker.tap_at(card, 0.9, 0.5)
    time.sleep(3)


def _on_break(walker, package, screen):
    """Frame 127:203593: off the line with the accepted order next. The specialist is put back on the line."""
    switch = walker.wait_for(
        package, lambda tree: walker._any_node_contains(tree, "Доступен для новых заказов"), "the availability switch", 30)
    walker.tap_at(switch, 0.9, 0.5)
    try:
        time.sleep(8)
        walker.capture_png(screen("today-break"))
    finally:
        back = walker.wait_for(
            package, lambda tree: walker.labelled(tree, {"Стать доступным"}), "the «Стать доступным» button", 30)
        walker.tap(back)
        time.sleep(8)


def today(walker, package, screen):
    _accept(walker, package, screen)
    walker.capture_png(screen("today-accepted"))
    _on_break(walker, package, screen)
    for label, name in STAGES:
        _slide(walker, package, label)
        walker.capture_png(screen(name))
        if name == "today-enroute":
            _share(walker, package, screen)


def solo(ui, package, number, shot):
    """The Home Services only master (no domain chip): 010, 029, 031, 033, then offline 086. It starts the work."""
    time.sleep(8)
    folder = ui["splash_output"].parent
    walker = SimpleNamespace(**ui)
    screen = lambda name: folder / f"pro-{name}.png"  # noqa: E731
    try:
        today(walker, package, screen)
        _slide(walker, package, "Начать работу")
        walker.capture_png(screen("today-progress"))
    except walker.PRO_OPTIONAL_ERRORS as error:
        print(f"Pro today: solo skipped: {walker.redact_log_line(str(error))}", flush=True)
        shot("solo-failure")
    dev_offline.splash_and_offline(ui, package, number, shot)


def schedule(walker, package, screen):
    walker._tap_tab(package, {SCHEDULE}, None, "Pro schedule", 60)
    time.sleep(5)
    walker.capture_png(screen("schedule-day"))
    walker._tap_tab(package, {PROFILE}, None, "Pro profile", 60)  # the frame's table is the company's page
    for step in ("Компания", "Рабочий график компании"):
        tour._step(walker, package, step)
    walker.capture_png(screen("company-hours"))
    _back_to_tabs(walker, package)


def route_map(walker, package, screen):
    _allow_location(walker, package)
    states._open(walker, package, MAP_ORDER)
    tour._step(walker, package, "Маршрут")
    time.sleep(8)  # the route and the map tiles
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
