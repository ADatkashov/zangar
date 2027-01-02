"""Pro account states on DEV (ZANGAR-HOME-SERVICES fixtures, #1510): other synthetic numbers, opened read only.

«pro-empty» is a specialist with no orders, notifications or reviews; «pro-unlinked» has the pro role and no specialist.
"""
import time
from types import SimpleNamespace

import dev_pro_finish
import dev_pro_today
import dev_pro_tour
from dev_pro_tour import HOME, ORDERS, PROFILE

ACCOUNTS = {
    "pro-empty": "+77019990006", "pro-unlinked": "+77019990007", "pro-restricted": "+77019990005",
    "pro-invited": "+77019990009", "pro-deactivated": "+77019990010", "pro-solo": "+77019990009", "pro-solo-finish": "+77019990009",
}
# The account-state titles (apps/zangar_pro strings waitingLinkTitle, notLinkedTitle): these screens have no tabs.
UNLINKED_TITLES = {
    "Ожидание подключения", "Аккаунт мастера не привязан",
    "Қосылуды күту", "Шебер аккаунты байланыстырылмаған",
    "Waiting to be linked", "Specialist account not linked",
    "Вы подключены", "Сіз қосылдыңыз", "You are connected",
    "Ваш аккаунт деактивирован компанией", "Сіздің аккаунтыңызды компания өшірген",
    "Your account has been deactivated by your company",
    "Доступ к аккаунту ограничен", "Аккаунт қолжетімділігі шектелген", "Account access is limited",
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


def invited(ui, package, number, shot):
    """«Проверить снова» where the state has it: «connected» for the invited number, «not linked» for a number no company knows."""
    time.sleep(8)
    shot("account")
    button = ui["labelled"](ui["nodes"](package), {"Проверить снова"})
    if button is not None:
        ui["tap"](button)
        time.sleep(8)
        shot("checked")


STEPS = {
    "pro-empty": ("pro", empty, False), "pro-unlinked": ("pro", invited, False),
    "pro-restricted": ("pro", unlinked, False), "pro-deactivated": ("pro", unlinked, False),
    "pro-invited": ("pro", invited, False), "pro-solo": ("pro", dev_pro_today.solo, False), "pro-solo-finish": ("pro", dev_pro_finish.run, False),
}
