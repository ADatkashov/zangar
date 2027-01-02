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
UNLINKED_ROW = row(r"^Not linked$")
APPLICATION_ROW = row(r"(?i)^(LLP|Sole trader) · ")  # the overline of an application row
ZONE_ROW = row(r" · Districts: \d+")

# Drawer entries the section sweep does not list.
MORE_SECTIONS = (("trust", {"Security & Trust"}), ("flags", {"Feature Flags"}))

# A section keeps its chip between routes, so a route on another chip comes after the ones on the first chip.
# The phone profile of a specialist opens from Companies: the «Specialists» section is the queue of connection requests.
# The phone draws no problem map (see WIDE_ROUTES) and no administrator profile.
ROUTES = (
    Route("company-card-team", "business", (tour.COMPANY_ROW,), scroll=1, backs=1),  # Companies chip: keep first
    Route("specialist-profile", "business", ("Specialists", SPECIALIST_ROW), scroll=1, backs=1),
    Route("specialist-services", "business", ("Specialists", SPECIALIST_ROW, "Services"), scroll=1, backs=1),
    Route("specialist-history", "business", ("Specialists", SPECIALIST_ROW, "History"), backs=1),
    Route("specialist-restrict", "business", ("Specialists", SPECIALIST_ROW, "Restrict"), backs=2),
    Route("specialist-unlinked", "business", ("Specialists", UNLINKED_ROW), scroll=1, backs=1),
    Route("company-application", "business", (row(r"^Applications( · \d+)?$"), "Approved", APPLICATION_ROW), scroll=1, backs=1),
    Route("order-overview-actions", "orders", (OPEN_ORDER,), scroll=1, backs=1),
    Route("order-reschedule", "orders", (OPEN_ORDER, "Move"), backs=2),
    Route("order-cancel", "orders", (OPEN_ORDER, "Cancel"), backs=2),
    Route("service-edit", "catalog", (SERVICE_ROW,), scroll=3, backs=1),
    # Z-100159 has an open dispute with a client photo; the named service has filled attributes (both DEV data).
    Route("dispute-evidence", "disputes", (row(r"№Z-100159\b"),), scroll=2, backs=1),
    Route("disputes-resolved", "disputes", (row(r"^Open · "), row(r"^Resolved"))),
    Route("service-attributes", "catalog", (row(r"Замена кухонного смесителя"),), scroll=3, backs=1),
    Route("support", "today", (row(r"^Support$"),), scroll=1),  # on a phone support opens from Today
    Route("support-ticket", "today", (row(r"^Support$"), row(r"^Order №Z-\d+")), scroll=1, backs=1),
    Route("support-sla", "today", (row(r"^Support$"), "Filters", "Priority"), backs=1),  # the figures sit in the sheet
    Route("reviews-published", "reviews", (row(r"^Published"),)),
    Route("review-analytics", "reviews", ("Complaints", "Analytics"), scroll=1),
    Route("banner-new-lower", "home-screen", ("Banners", "Create banner"), scroll=2, backs=1),
    Route("marketing-mailings", "marketing", (), ("Dashboard", "Mailings")),
    Route("geo-zone-edit", "geography", ("Service zones", ZONE_ROW), scroll=1, backs=1),
    Route("trust-roles", "trust", (), ("Overview", "Roles and permissions")),
    # Direct payment has no «Refunds» chip, so the row of chips is entered through «Payments».
    Route("finance-tabs", "finance", (), ("Payments", "Payment mode", "Partner payouts")),
    Route("feature-flags", "flags"),
    Route("settings-all", "settings", (), scroll=3),
)


# Screens drawn at 1440 only, and the map toggle: taken at 720 dp, where the phone shell stays but the tabs exist.
WIDE_ROUTES = (
    Route("orders-map", "orders", ("Map",)),
    Route("wide-catalog-categories", "catalog", ("Categories",)),
    Route("wide-catalog-category-new", "catalog", ("Categories", "Add category"), backs=1),
    Route("wide-analytics", "analytics", (), (
        "Overview", "Clients", "Business", "Specialists", "Services", "Finance", "Conversion & retention", "Reports")),
    Route("wide-admin-new", "admins", ("Add administrator",), backs=1),
    Route("wide-admin-audit", "admins", (), ("Audit log",)),
    # From 600 dp the profile adds the documents and «Deactivate».
    Route("wide-specialist-profile", "business", ("Specialists", SPECIALIST_ROW), scroll=2, backs=1),
)
WIDE_DENSITY = "240"  # 720 dp: the map toggle is drawn from 600 dp, the catalog categories from 700 dp


def _host(ui):
    time.sleep(8)
    return SimpleNamespace(**{**ui, "CONTROL_SECTIONS": tuple(ui["CONTROL_SECTIONS"]) + MORE_SECTIONS})


def run(ui, package, number, shot):
    tour.run(_host(ui), package, ui["splash_output"].parent / "control-home.png", ROUTES)


def run_wide(ui, package, number, shot):
    """A separate run: both passes together would not fit the job's time limit."""
    host, folder = _host(ui), ui["splash_output"].parent
    try:
        host.adb("shell", "wm", "density", WIDE_DENSITY)
        time.sleep(5)
        tour.run(host, package, folder / "control-home.png", WIDE_ROUTES)
    finally:
        host.adb("shell", "wm", "density", "reset")


STEPS = {"control-states": ("control", run, False), "control-wide": ("control", run_wide, False)}
