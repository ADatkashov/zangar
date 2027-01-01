"""Read-only sweep of the Pro sub-screens that have a Design V3.1 frame but no DEV capture yet.

Every step only opens a screen, a tab segment or a dialog, takes a picture and presses Back: nothing is typed, saved,
sent, accepted or deleted. A step that fails is reported and skipped.
"""
import time

HOME, ORDERS, SCHEDULE, PROFILE = "Сегодня", "Заказы", "Расписание", "Профиль"

# (screenshot name, bottom tab, labels tapped one after another)
ROUTES = (
    ("notifications", HOME, ("Уведомления",)),
    ("orders-new", ORDERS, ("Новые",)),
    ("orders-active", ORDERS, ("Активные",)),
    ("orders-history", ORDERS, ("История",)),
    ("orders-filter", ORDERS, ("Все", "Фильтр")),
    ("schedule-week", SCHEDULE, ("Неделя",)),
    ("schedule-month", SCHEDULE, ("Месяц",)),
    ("schedule-search", SCHEDULE, ("День", "История и поиск")),
    ("my-data", PROFILE, ("Мои данные",)),
    ("company", PROFILE, ("Компания",)),
    ("company-hours", PROFILE, ("Компания", "Рабочий график компании")),
    ("specialization", PROFILE, ("Моя специализация",)),
    ("settings", PROFILE, ("Настройки",)),
    ("language", PROFILE, ("Настройки", "Язык")),
    ("theme", PROFILE, ("Настройки", "Тема приложения")),
    ("security", PROFILE, ("Безопасность",)),
    ("passkey", PROFILE, ("Безопасность", "Управление Passkey")),
    ("devices", PROFILE, ("Безопасность", "Активные устройства")),
    ("help", PROFILE, ("Помощь и поддержка",)),
    ("support-new", PROFILE, ("Помощь и поддержка", "Создать обращение")),
    ("support-requests", PROFILE, ("Помощь и поддержка", "Мои обращения")),
    ("disputes", PROFILE, ("Помощь и поддержка", "Мои споры")),
    # Last: the confirmation is only photographed and then dismissed with Back.
    ("sign-out-confirm", PROFILE, ("Настройки", "Выйти")),
)
BUDGET_SECONDS = 420


def _back_to_tabs(walker, package):
    """Press Back until the bottom bar is there: a pushed screen, sheet or dialog hides it."""
    for _ in range(4):
        tree = walker.nodes(package)
        if walker.labelled(tree, {PROFILE}) is not None and walker.labelled(tree, {HOME}) is not None:
            return
        walker.adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)


def _scroll_to_top(walker):
    for _ in range(3):
        walker.adb("shell", "input", "swipe", "540", "700", "540", "1700", "300")


def run(walker, package, screen, routes=ROUTES, budget=BUDGET_SECONDS):
    """Visit each route; return the names that were captured."""
    done, deadline = [], time.monotonic() + budget
    for name, tab, labels in routes:
        if time.monotonic() > deadline:
            print(f"Pro tour stopped at {name}: time budget used", flush=True)
            break
        try:
            _back_to_tabs(walker, package)
            walker._tap_tab(package, {tab}, None, f"Pro {name}", 30)
            _scroll_to_top(walker)
            for label in labels:
                time.sleep(2)
                node = walker._find_in_list(package, lambda tree, wanted=label: walker.labelled(tree, {wanted}), f"Pro {name} «{label}»")
                walker.tap(node)
            time.sleep(4)
            walker.capture_png(screen(name))
            done.append(name)
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro tour skipped {name}: {walker.redact_log_line(str(error))}", flush=True)
    _back_to_tabs(walker, package)
    return done
