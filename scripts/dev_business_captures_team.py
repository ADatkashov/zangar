"""DEV screenshots of the ZANGAR Business team screens (BZ-V3-071..080), read only.

Device access comes from the caller (`ui` is dev-login-capture's namespace). The app starts signed in with the tab bar
visible. Forms and sheets are only opened, captured and left with BACK: nothing here saves, sends or confirms.
"""
import re
import time

TEAM_TAB = {"Команда", "Team"}  # the Kazakh label is the Russian one
# A filter chip over the list: the add button below the rows is off screen in a long team.
TEAM_READY = {"Неактивные", "Белсенді емес", "Inactive"}
# The synthetic DEV specialist with orders and a linked Pro account (dev_device_fixtures.py).
SPECIALIST = "Ерлан"

ADD_BUTTON = {"Добавить сотрудника", "Қызметкер қосу", "Add employee"}
ADD_TITLE = {"Новый сотрудник", "Жаңа қызметкер", "New specialist"}
PROFILE_TITLE = {"Сотрудник", "Қызметкер", "Specialist"}
EDIT_BUTTON = {"Редактировать профиль", "Профильді өңдеу", "Edit profile"}
SAVE_BUTTON = {"Сохранить изменения", "Өзгерістерді сақтау", "Save changes"}  # waited for, never pressed
ORDERS_ROW = {"Заказы сотрудника", "Қызметкердің тапсырыстары", "Specialist orders"}
ORDERS_EMPTY = {"Заказов пока нет", "Әзірге тапсырыс жоқ", "No orders yet"}
REVIEWS_ROW = {"Отзывы", "Пікірлер", "Reviews"}
REVIEWS_EMPTY = {"Отзывов пока нет", "Пікірлер әлі жоқ", "No reviews yet"}
# A row means the list has arrived: an order starts with its time, a review with its score.
ORDER_ROW = re.compile(r"^\d{2}:\d{2}$", re.MULTILINE)
REVIEW_ROW = re.compile(r"^(?:[1-5] из 5|5-тен [1-5]|[1-5] of 5) · ", re.MULTILINE)
PRO_ROW = {"Подключение к ZANGAR Pro", "ZANGAR Pro-ға қосу", "Connect to ZANGAR Pro"}
PRO_READY = {"Обновить статус", "Статусты жаңарту", "Refresh status"}
DEACTIVATE_BUTTON = {"Деактивировать", "Өшіру", "Deactivate"}
DEACTIVATE_TITLE = {"Деактивировать сотрудника?", "Қызметкерді өшіру керек пе?", "Deactivate this specialist?"}
ACTIVATE_BUTTON = {"Активировать сотрудника", "Қызметкерді қосу", "Activate specialist"}
ACTIVATE_TITLE = {"Активировать сотрудника?", "Қызметкерді қосу керек пе?", "Activate this specialist?"}
INACTIVE_STATE = {"Неактивен", "Белсенді емес", "Inactive"}
INVITE_PENDING = {"Приглашение отправлено", "Шақыру жіберілді", "Invitation sent"}
INVITE_EXPIRED = {"Приглашение истекло", "Шақыру мерзімі өтті", "Invitation expired"}
INVITE_ROW = {"Приглашение", "Шақыру", "Invitation"}
INVITE_READY = {"Отправить повторно", "Қайта жіберу", "Send again"}  # waited for, never pressed
MEMBERS_ROW = {"Участники компании", "Компания мүшелері", "Company members"}
MEMBER_CARD = "· ID "  # "Joined 01.02.2027 · ID 1a2b3c4d"


def _open_team(ui, package):
    ui["_tap_tab"](package, TEAM_TAB, lambda tree: ui["labelled"](tree, TEAM_READY), "Business team")
    time.sleep(3)


def _to_tabs(ui, package):
    """BACK until the tab bar is there again; an empty dump is read again, so BACK never leaves the app."""
    for _ in range(6):
        tree = ui["nodes"](package)
        if ui["labelled"](tree, ui["BUSINESS_PROFILE"]) is not None:
            return
        if tree:
            ui["adb"]("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)


def _press(ui, package, labels, description):
    """Scroll to a control that only opens something, and tap it."""
    ui["tap"](ui["_find_in_list"](package, lambda tree: ui["labelled"](tree, labels), description))
    time.sleep(2)


def _await(ui, package, labels, description, seconds=60):
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, labels), description, seconds)


def _shot(ui, screen, name):
    time.sleep(2)
    ui["capture_png"](screen(name))


def _open_profile(ui, package, match, description):
    ui["tap"](ui["_find_in_list"](package, match, description))
    time.sleep(2)
    _await(ui, package, PROFILE_TITLE, "the employee profile")


def _open_specialist(ui, package):
    _open_team(ui, package)
    _open_profile(ui, package, lambda tree: ui["containing"](tree, SPECIALIST), "the DEV specialist")


def _loaded(ui, tree, empty_labels, row):
    """The node that shows a list has arrived: its empty state, or a row of it."""
    empty = ui["labelled"](tree, empty_labels)
    if empty is not None:
        return empty
    return next((n for n in tree if row.search(n.get("content-desc", "") or n.get("text", ""))), None)


def add_form(ui, package, screen):
    _open_team(ui, package)
    _press(ui, package, ADD_BUTTON, "the add employee button")
    _await(ui, package, ADD_TITLE, "the add employee form")
    _shot(ui, screen, "employee-add")


def edit_form(ui, package, screen):
    _open_specialist(ui, package)
    _press(ui, package, EDIT_BUTTON, "the edit profile button")
    _await(ui, package, SAVE_BUTTON, "the edit employee form")
    _shot(ui, screen, "employee-edit")


def _specialist_list(ui, package, screen, row, empty_labels, item, name):
    _open_specialist(ui, package)
    _press(ui, package, row, f"the {name} row")
    ui["wait_for"](package, lambda tree: _loaded(ui, tree, empty_labels, item), f"the {name} list", 120)
    _shot(ui, screen, name)


def orders(ui, package, screen):
    _specialist_list(ui, package, screen, ORDERS_ROW, ORDERS_EMPTY, ORDER_ROW, "employee-orders")


def reviews(ui, package, screen):
    _specialist_list(ui, package, screen, REVIEWS_ROW, REVIEWS_EMPTY, REVIEW_ROW, "employee-reviews")


def pro_link(ui, package, screen):
    _open_specialist(ui, package)
    _press(ui, package, PRO_ROW, "the ZANGAR Pro row")
    _await(ui, package, PRO_READY, "the ZANGAR Pro screen")
    _shot(ui, screen, "employee-pro-link")


def deactivate_sheet(ui, package, screen):
    _open_specialist(ui, package)
    _press(ui, package, DEACTIVATE_BUTTON, "the deactivate button")
    _await(ui, package, DEACTIVATE_TITLE, "the deactivation sheet")
    _shot(ui, screen, "employee-deactivate")


def members(ui, package, screen):
    _open_team(ui, package)
    _press(ui, package, MEMBERS_ROW, "the company members row")
    ui["wait_for"](package, lambda tree: ui["containing"](tree, MEMBER_CARD), "the company members", 60)
    _shot(ui, screen, "company-members")


def _team_card(ui, tree, states):
    """A team row showing one of [states]. Rows merge several lines; the filter chip with the same word has one."""
    return next(
        (n for n in tree if "\n" in n.get("content-desc", "") and ui["labelled"]([n], states) is not None),
        None,
    )


def _open_by_state(ui, package, states, missing):
    """Open the first specialist in this state. False when the DEV team has none: that is data, not a failure."""
    _open_team(ui, package)
    try:
        _open_profile(ui, package, lambda tree: _team_card(ui, tree, states), missing)
    except RuntimeError as error:
        print(f"Business team capture not available, no {missing}: {error}", flush=True)
        return False
    return True


def activate_sheet(ui, package, screen):
    if not _open_by_state(ui, package, INACTIVE_STATE, "inactive specialist"):
        return
    _press(ui, package, ACTIVATE_BUTTON, "the activate button")
    _await(ui, package, ACTIVATE_TITLE, "the activation sheet")
    _shot(ui, screen, "employee-activate")


def _invitation(ui, package, screen, states, name):
    if not _open_by_state(ui, package, states, f"specialist for {name}"):
        return
    _press(ui, package, INVITE_ROW, "the invitation row")
    _await(ui, package, INVITE_READY, "the invitation screen")
    _shot(ui, screen, name)


def invite_pending(ui, package, screen):
    _invitation(ui, package, screen, INVITE_PENDING, "employee-invite-pending")


def invite_expired(ui, package, screen):
    _invitation(ui, package, screen, INVITE_EXPIRED, "employee-invite-expired")


# Screenshot name -> how to reach it. Each one starts at the tab bar and is optional on its own.
STEPS = {
    "employee-add": add_form,
    "employee-edit": edit_form,
    "employee-orders": orders,
    "employee-reviews": reviews,
    "employee-pro-link": pro_link,
    "employee-deactivate": deactivate_sheet,
    "employee-activate": activate_sheet,
    "employee-invite-pending": invite_pending,
    "employee-invite-expired": invite_expired,
    "company-members": members,
}


def capture(ui, package, screen):
    for name, step in STEPS.items():
        with ui["_optional_step"](package, name, screen(name + "-failure")):
            step(ui, package, screen)
            _to_tabs(ui, package)
