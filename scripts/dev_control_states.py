"""Control screens the nested sweep (dev_control_tour) does not reach: specialist tabs, action dialogs, other queues.

Read only: dialogs are opened and left with Back, nothing is filled or confirmed. The demo order is a DEV fixture; a route whose target is absent is reported
and skipped.
"""
import time
from types import SimpleNamespace

import dev_control_tour as tour
from dev_control_tour import Route, row

SPECIALIST_ROW = row(r"^Smoke Pro")  # the newest ones come first; the demo specialist is far down the pages
OPEN_ORDER = row(r"№Z-100253\b")  # a demo order with a visit ahead, near the top of the list
SERVICE_ROW = row(r"^from [\d\s]+₸")

# A section keeps its chip between routes, so a route on another chip comes after the ones on the first chip.
# The phone draws no problem map, review analytics or security journal (#1576), so there is no route to them.
ROUTES = (
    Route("specialist-services", "specialists", ("All", SPECIALIST_ROW, "Services"), scroll=1, backs=1),
    Route("specialist-history", "specialists", ("All", SPECIALIST_ROW, "Order history"), backs=2),
    Route("order-reschedule", "orders", (OPEN_ORDER, "Reschedule visit"), backs=2),
    Route("order-cancel", "orders", (OPEN_ORDER, "Cancel order"), backs=2),
    Route("service-edit", "catalog", (SERVICE_ROW,), scroll=3, backs=1),
    # Z-100159 has an open dispute with a client photo; the named service has filled attributes (both DEV data).
    Route("dispute-evidence", "disputes", (row(r"№Z-100159\b"),), scroll=2, backs=1),
    Route("disputes-resolved", "disputes", (row(r"^Open · "), row(r"^Resolved"))),
    Route("service-attributes", "catalog", (row(r"Замена кухонного смесителя"),), scroll=3, backs=1),
    Route("support", "today", (row(r"^Support$"),), scroll=1),  # on a phone support opens from Today
    Route("support-ticket", "today", (row(r"^Support$"), row(r"^Order №Z-\d+")), scroll=1, backs=1),
    Route("reviews-published", "reviews", (row(r"^Published"),)),
    Route("review-analytics", "reviews", ("Complaints", "Analytics"), scroll=1),
    Route("finance-partner-payouts", "finance", (), ("Refunds", "Partner payouts")),
    Route("admin-profile", "admins", (row(r"Super administrator"),), backs=1),
    Route("settings-all", "settings", (), scroll=3),
)


MAP_ROUTE = Route("orders-map", "orders", ("Map",))
MAP_DENSITY = "250"  # about 690 dp wide: the list/map toggle is drawn from 600 dp


def run(ui, package, number, shot):
    time.sleep(8)
    folder = ui["splash_output"].parent
    host = SimpleNamespace(**ui)
    tour.run(host, package, folder / "control-home.png", ROUTES)
    try:
        host.adb("shell", "wm", "density", MAP_DENSITY)
        time.sleep(5)
        tour.run(host, package, folder / "control-home.png", (MAP_ROUTE,))
    finally:
        host.adb("shell", "wm", "density", "reset")


STEPS = {"control-states": ("control", run, False)}
