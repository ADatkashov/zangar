"""Pro account states on DEV (ZANGAR-HOME-SERVICES fixtures, #1510): other synthetic numbers, opened read only.

«pro-empty» is a specialist with no orders, notifications or reviews; «pro-unlinked» has the pro role and no specialist.
"""
import time
from types import SimpleNamespace

import dev_pro_tour
from dev_pro_tour import HOME, ORDERS, PROFILE

ACCOUNTS = {"pro-empty": "+77019990006", "pro-unlinked": "+77019990007"}
# The account-state titles (apps/zangar_pro strings waitingLinkTitle, notLinkedTitle): these screens have no tabs.
UNLINKED_TITLES = {
    "Ожидание подключения", "Аккаунт мастера не привязан",
    "Қосылуды күту", "Шебер аккаунты байланыстырылмаған",
    "Waiting to be linked", "Specialist account not linked",
}
EMPTY_ROUTES = (
    ("empty-notifications", HOME, ("Уведомления",)),
    ("empty-orders-new", ORDERS, ("Новые",)),
    ("empty-orders-active", ORDERS, ("Активные",)),
    ("empty-orders-history", ORDERS, ("История",)),
    ("empty-reviews", PROFILE, ("Отзывы и рейтинг",)),
)


def empty(ui, package, number, shot):
    time.sleep(8)
    shot("today")
    folder = ui["splash_output"].parent
    dev_pro_tour.run(SimpleNamespace(**ui), package, lambda name: folder / f"pro-{name}.png", EMPTY_ROUTES)


def unlinked(ui, package, number, shot):
    time.sleep(8)
    shot("account")


STEPS = {"pro-empty": ("pro", empty, False), "pro-unlinked": ("pro", unlinked, False)}
