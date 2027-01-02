"""Control screens the nested sweep (dev_control_tour) does not reach: demo cards with data, action dialogs, other queues.

Read only: dialogs are opened and left with Back, nothing is filled or confirmed. The demo order, company and specialist
are DEV fixtures; a route whose target is absent is reported and skipped.
"""
import time
from types import SimpleNamespace

import dev_control_tour as tour
from dev_control_tour import Route, row

DEMO_COMPANY = row(r"Дом в порядке")
DEMO_SPECIALIST = row(r"^Ерлан Омаров")
NEW_ORDER = row(r"№Z-100244\b")  # a synthetic client's order still waiting: it can be moved or cancelled
SERVICE_ROW = row(r"^from [\d\s]+₸")
SUPPORT = ("Filters and actions", "Questions")  # on a phone the other queue is inside the filters sheet

ROUTES = (
    Route("company-demo", "business", (DEMO_COMPANY,), scroll=1, backs=1),
    Route("specialist-demo", "specialists", (DEMO_SPECIALIST,), scroll=2, backs=1),
    Route("specialist-services", "specialists", (DEMO_SPECIALIST, "Services"), scroll=1, backs=1),
    Route("specialist-history", "specialists", (DEMO_SPECIALIST, "Order history"), backs=2),
    Route("order-reschedule", "orders", (NEW_ORDER, "Reschedule visit"), backs=2),
    Route("order-cancel", "orders", (NEW_ORDER, "Cancel order"), backs=2),
    Route("orders-map", "orders", ("Map",), backs=1),
    Route("service-edit", "catalog", (SERVICE_ROW,), scroll=3, backs=1),
    Route("disputes-resolved", "disputes", (row(r"^Resolved"),)),
    Route("support", "disputes", SUPPORT, scroll=1),
    Route("support-ticket", "disputes", SUPPORT + (row(r"Z-\d+"),), scroll=1, backs=1),
    Route("reviews-published", "reviews", (row(r"^Published"),)),
    Route("reviews-analytics", "reviews", (row(r"Analytics"),), scroll=1),
    Route("finance-partner-payouts", "finance", (), ("Refunds", "Partner payouts")),
    Route("admins-security", "admins", ("Security",), scroll=1),
    Route("admin-profile", "admins", (row(r"Super administrator"),), backs=1),
    Route("settings-all", "settings", (), scroll=3),
)


def run(ui, package, number, shot):
    time.sleep(8)
    folder = ui["splash_output"].parent
    tour.run(SimpleNamespace(**ui), package, folder / "control-home.png", ROUTES)


STEPS = {"control-states": ("control", run, False)}
