"""Read-only sweep of the Pro sub-screens that have a Design V3.1 frame but no DEV capture yet.

Every step only opens a screen, a tab segment, a list row, a sheet or a dialog, takes a picture and presses Back:
nothing is typed, saved, toggled, sent, accepted or deleted. A step that fails is reported and skipped.
"""
import re
import time

HOME, ORDERS, SCHEDULE, PROFILE = "Сегодня", "Заказы", "Расписание", "Профиль"


def _row(pattern):
    """A matcher for the first node with a label line matching [pattern]: rows whose text depends on DEV data."""
    wanted = re.compile(pattern)

    def match(tree):
        return next(
            (
                node
                for node in tree
                if any(wanted.search(line) for key in ("text", "content-desc") for line in node.get(key, "").splitlines())
            ),
            None,
        )

    match.__name__ = pattern
    return match


def availability_word(tree):
    """The state word beside the Today switch; it opens the sheet. Never the switch itself, which saves at once."""
    return next(
        (
            node
            for node in tree
            if (node.get("content-desc") or node.get("text")) in ("На линии", "Перерыв") and node.get("checkable") != "true"
        ),
        None,
    )


SUPPORT_ROW = _row(r"^(Открыто|Есть ответ) · ")
DISPUTE_ROW = _row(r"^(Открыт|Решён|Отклонён|Отменён) · ")
REVIEW_ROW = _row(r"^Оценка [1-5] из 5$")
# Offered only once the server has a rating (at least one published review).
RATING_BUTTON = _row(r"^Мой рейтинг$")

# (screenshot name, bottom tab, steps tapped one after another): a step is a visible label or a matcher of the UI tree.
# The frames that depend on DEV data or were cut by the time budget come first. «company-hours» is also the
# «Мой рабочий график» screen (PR-HS-059).
ROUTES = (
    ("support-requests", PROFILE, ("Помощь и поддержка", "Мои обращения")),
    ("support-request-details", PROFILE, ("Помощь и поддержка", "Мои обращения", SUPPORT_ROW)),
    ("disputes", PROFILE, ("Помощь и поддержка", "Мои споры")),
    ("dispute-details", PROFILE, ("Помощь и поддержка", "Мои споры", DISPUTE_ROW)),
    ("review-details", PROFILE, ("Отзывы и рейтинг", REVIEW_ROW)),
    ("rating", PROFILE, ("Отзывы и рейтинг", RATING_BUTTON)),
    # The sheet is closed with Back: its switch and «Сохранить» are never touched.
    ("availability", HOME, (availability_word,)),
    # The confirmation is only photographed and then dismissed with Back.
    ("sign-out-confirm", PROFILE, ("Настройки", "Выйти")),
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
)
BUDGET_SECONDS = 660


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


def _find(walker, package, name, step):
    """A label may sit anywhere in a list; a matcher's target is at the top, so nothing is scrolled for it."""
    if callable(step):
        return walker.wait_for(package, step, f"Pro {name} «{step.__name__}»", 20)
    return walker._find_in_list(package, lambda tree: walker.labelled(tree, {step}), f"Pro {name} «{step}»")


def run(walker, package, screen, routes=ROUTES, budget=BUDGET_SECONDS):
    """Visit each route; return the names that were captured."""
    done, deadline = [], time.monotonic() + budget
    for name, tab, steps in routes:
        if time.monotonic() > deadline:
            print(f"Pro tour stopped at {name}: time budget used", flush=True)
            break
        try:
            _back_to_tabs(walker, package)
            walker._tap_tab(package, {tab}, None, f"Pro {name}", 30)
            _scroll_to_top(walker)
            for step in steps:
                time.sleep(2)
                walker.tap(_find(walker, package, name, step))
            time.sleep(4)
            walker.capture_png(screen(name))
            done.append(name)
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro tour skipped {name}: {walker.redact_log_line(str(error))}", flush=True)
    _back_to_tabs(walker, package)
    return done
