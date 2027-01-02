"""Read-only sweep of the Control nested screens (cards, tabs, side panels) that the section sweep does not open.

A route opens a section, taps chips or the first row of a list, takes pictures and goes back. Nothing is typed, saved,
published, blocked or decided. A step that finds nothing is reported and the next route starts.
"""
import re
import time
from dataclasses import dataclass

BACKS = 4
BUDGET_SECONDS = 1850


@dataclass(frozen=True)
class Route:
    name: str  # screenshot name
    section: str  # a CONTROL_SECTIONS name, or "today"/"orders" for a bottom tab
    steps: tuple = ()  # a label to tap, or a pattern that finds the first row of a list
    tabs: tuple = ()  # chips of the opened screen, each captured after the route's own picture
    backs: int = 0  # Back presses after the route: a detail that keeps the bottom bar would stay in its section
    scroll: int = 0  # further screenfuls of a long screen, captured before any tab is tapped


def row(pattern):
    return re.compile(pattern)


CLIENT_ROW = row(r"\d+ order\(s\)")
ORDER_ROW = row(r"№Z-\d+")

COMPANY_ROW = row(r"Orders: \d+")
SPECIALIST_ROW = row(r"^Smoke Pro")

# Forms and dialogs are opened and left with Back: no field is filled and no confirming button is pressed.
FORMS = (
    Route("client-block", "clients", (CLIENT_ROW, "Block"), backs=2),
    Route("company-new", "business", ("Create partner",), backs=1),
    Route("company-add-specialist", "business", (COMPANY_ROW, "Add specialist"), backs=2),
    Route("catalog-service-new", "catalog", ("Services", "Add service"), backs=1),
    Route("catalog-category-new", "catalog", ("Categories", "Add category"), backs=1),
    Route("catalog-category-edit", "catalog", ("Categories", "Electrical"), backs=1),
    Route("finance-payouts", "finance", ("Payments",), ("Reports",)),
    Route("analytics", "analytics", (),
          ("Clients", "Business", "Specialists", "Services", "Finance", "Conversion & retention", "Reports")),
    Route("banner-new", "home-screen", ("Banners", "Create banner"), backs=1),
    Route("collection-new", "home-screen", ("Collections", "Create collection"), backs=1),
    Route("promo-new", "marketing", ("Promo codes", "New promo code"), backs=2),
    Route("zone-new", "geography", ("Service zones", "Create zone"), backs=1),
    Route("admin-new", "admins", ("Add administrator",), backs=1),
    Route("notification-settings", "settings", ("Notification settings",), backs=1),
)

ROUTES = FORMS + (
    Route("client-card", "clients", (CLIENT_ROW,), ("Orders", "Addresses")),
    Route("client-card-reviews", "clients", (CLIENT_ROW, "More", "Reviews")),
    Route("client-card-disputes", "clients", (CLIENT_ROW, "More", "Disputes")),
    Route("company-card", "business", (COMPANY_ROW,)),
    Route("company-applications", "business", ("Applications",)),
    Route("specialist", "specialists", (SPECIALIST_ROW,), ("Order history",)),
    Route("specialist-requests", "specialists", ("Connection requests",)),
    Route("order", "orders", (ORDER_ROW,),
          ("Estimate", "Contact", "Photos", "More")),  # «More» opens the menu of the remaining sections
    Route("catalog-service", "catalog", (row(r"^from [\d\s]+₸"),), backs=1),
    Route("catalog-categories", "catalog", ("Categories",)),
    Route("catalog-geography", "catalog", ("Geography",)),
    Route("finance-payment", "finance", (ORDER_ROW,)),
    Route("finance-refunds", "finance", ("Refunds",)),
    Route("finance-reconciliation", "finance", ("Reconciliation",)),
    Route("dispute", "disputes", (ORDER_ROW,)),
    Route("review", "reviews", (ORDER_ROW,), backs=1),
    Route("review-complaints", "reviews", ("Complaints",)),
    Route("home-banners", "home-screen", ("Banners",)),
    Route("home-collections", "home-screen", ("Collections",)),
    Route("admin", "admins", (row(r"^sub "),)),
    Route("audit-log", "admins", ("Audit log",)),
    Route("order-rules", "settings", ("Order rules",)),
    Route("system-monitoring", "settings", ("System monitoring",)),
    Route("geo-city", "geography", (row(r"^Almaty"),), backs=1),
    Route("geo-zones", "geography", ("Service zones",)),
    Route("geo-coverage", "geography", ("Service coverage",)),
)


def _lines(node):
    return [line for attribute in ("text", "content-desc") for line in (node.get(attribute) or "").splitlines()]


def find(tree, step):
    """The first node with the label as a whole line, or with a line the row pattern matches."""
    hit = step.search if isinstance(step, re.Pattern) else step.__eq__
    return next((node for node in tree if any(hit(line) for line in _lines(node))), None)


def _centre_y(node):
    numbers = [int(value) for value in re.findall(r"\d+", node.get("bounds") or "")]
    return (numbers[1] + numbers[3]) // 2 if len(numbers) == 4 else None


class Tour:
    def __init__(self, host, package, output):
        self.h, self.package, self.output = host, package, output
        self.sections = dict(host.CONTROL_SECTIONS)

    def shot(self, name):
        time.sleep(self.settle)
        self.h.capture_png(self.output.with_name(self.output.stem.replace("-home", "-" + name) + self.output.suffix))

    settle = 8  # DEV data loads take several seconds

    def back(self):
        self.h.adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)

    def home(self):
        """Goes back until the bottom bar shows; never presses Back on the bar itself, that would leave the app.

        A full-screen card has its own «More» chip, so a screen with a Back button is not taken for the bar.
        """
        for _ in range(BACKS):
            tree = self.h.nodes(self.package)
            if not tree:
                self.relaunch()  # a Back of a view drawn inside a section closed the app
            elif find(tree, "Back") is None and self.h.labelled(tree, self.h.CONTROL_MORE) is not None:
                return
            else:
                self.back()

    def relaunch(self):
        self.h.adb("shell", "monkey", "-p", self.package, "-c", "android.intent.category.LAUNCHER", "1")
        time.sleep(20)

    def open_section(self, name):
        h = self.h
        self.home()
        if name == "today":
            h._tap_tab(self.package, {"Today", "Сегодня", "Бүгін"}, None, "Control today")
        elif name == "orders":
            h._tap_tab(self.package, h.CONTROL_ORDERS_TAB, None, "Control orders")
        else:
            h._tap_tab(self.package, h.CONTROL_MORE, None, "Control more")
            time.sleep(1)
            h.tap(h._swipe_drawer_until(self.package, lambda tree: h.labelled(tree, self.sections[name]), name))
        time.sleep(10)

    def tap(self, step, row_y=None):
        """Taps the step; a chip off the screen is reached by swiping the row at row_y. Returns the chip's height."""
        for attempt in range(4):
            node = find(self.h.nodes(self.package), step)
            if node is not None:
                self.h.tap(node)
                time.sleep(2)
                return _centre_y(node)
            if row_y is None:
                time.sleep(4)
                if attempt:  # still absent after a wait: it is below the fold of a card
                    self.h.adb("shell", "input", "swipe", "540", "1700", "540", "700", "400")
            else:
                self.h.adb("shell", "input", "swipe", "900", str(row_y), "200", str(row_y), "400")
                time.sleep(1)
        raise RuntimeError(f"not found: {getattr(step, 'pattern', step)}")

    def run(self, route):
        self.open_section(route.section)
        row_y = None
        for step in route.steps:
            self.tap(step)
        self.shot(route.name)
        for page in range(1, route.scroll + 1):
            self.h.adb("shell", "input", "swipe", "540", "1700", "540", "600", "600")
            self.shot(f"{route.name}-page{page + 1}")
        for label in route.tabs:
            tapped_y = self.tap(label, row_y)
            row_y = row_y or tapped_y  # the chip row; a later label may also name an app bar button
            self.shot(route.name + "-" + re.sub(r"\W+", "-", label.lower()).strip("-"))
        for _ in range(route.backs):
            self.back()


def run(host, package, output, routes=ROUTES):
    tour, failed, started = Tour(host, package, output), [], time.monotonic()
    host.adb("shell", "cmd", "uimode", "night", "no")
    for route in routes:
        if time.monotonic() - started > BUDGET_SECONDS:
            failed.append(f"{route.name}: out of time")
            continue
        try:
            tour.run(route)
        except RuntimeError as error:
            failed.append(f"{route.name}: {error}")
            host.label_dump(package)
    if failed:
        print("Control nested screens not captured: " + "; ".join(failed))
