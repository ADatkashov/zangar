"""DEV screenshots of the ZANGAR Business order and dispute screens, driven over adb. Read only.

The caller starts on the signed-in Business app with the tab bar visible. Device access is dev-login-capture's
namespace (`ui`). Every screen is its own optional step that starts from the tab bar, so a missing order state costs
only its own screenshot. Nothing here presses a button that sends a decision, an assignment, a time, a price,
a completion or a message: a screen or sheet is opened, captured and left with BACK.
"""
import re
import time

# Order list filters and the status tags of its rows (a filter reads "New 2", a tag only its status).
FILTER_NEW = {"New", "Новые", "Жаңа"}
FILTER_WAITING = {"Waiting", "Ожидают", "Күтуде"}
FILTER_IN_WORK = {"In progress", "В работе", "Жұмыста"}
FILTER_COMPLETED = {"Completed", "Выполненные", "Аяқталған"}
FILTER_CANCELLED = {"Cancelled", "Отменённые", "Болдырылмаған"}
TAG_ASSIGNED = {"Assigned", "Назначен", "Тағайындалды"}
TAG_IN_PROGRESS = {"In progress", "В работе", "Жұмыста"}
TAG_CANCELLED = {"Cancelled", "Отменена", "Болдырылмады"}

# Buttons that only open a screen or a sheet.
ACCEPT = {"Accept", "Принять", "Қабылдау"}
DECLINE = {"Decline", "Отклонить", "Қабылдамау"}
CHANGE_MASTER = {"Change specialist", "Сменить мастера", "Шеберді ауыстыру"}
RESCHEDULE = {"Reschedule", "Перенести", "Көшіру"}
COMPLETE = {"Complete order", "Завершить заказ", "Тапсырысты аяқтау"}  # opens the check; sending needs its checkbox
PHOTO_REPORT = {"Photo report", "Фотоотчёт", "Фотоесеп"}

# What proves that the opened screen is on show.
ACCEPT_SHEET = {"Accept without a master", "Принять без мастера", "Шеберсіз қабылдау"}
DECLINE_SHEET = {"Specify the decline reason", "Укажите причину отказа", "Бас тарту себебін көрсетіңіз"}
PICKER_BUTTON = {"Replace specialist", "Заменить мастера", "Шеберді ауыстыру"}  # the sheet's button, never pressed
RESCHEDULE_SCREEN = {"New date", "Новая дата", "Жаңа күн"}
SLOTS_NONE = {"На этот день нет свободного времени.", "Бұл күні бос уақыт жоқ.", "No free time on this day."}
DAY_CHIP = re.compile(r"\A\D{2,4}\s+\d{1,2}\Z")  # «сб 3» in the reschedule date row
ESTIMATE_SCREEN = {"Estimate history", "История сметы", "Смета тарихы"}
COMPLETE_SCREEN = {"Check the result", "Проверьте результат", "Нәтижені тексеріңіз"}
PHOTO_SCREEN = {"Before work", "До работ", "Жұмысқа дейін"}
DISPUTE_TITLES = ("Dispute №", "Спор №", "Дау №")
# An estimate row names the customer's answer beside the amount.
ESTIMATE_STATES = (
    "waiting for the customer", "approved", "declined", "rejected", "withdrawn",
    "ждёт ответа", "согласован", "отклонен", "отклонён", "отозван",
    "жауабы", "келіс", "қабылданбад", "қайтарыл",
)
ESTIMATE_TRIES = 3  # orders opened per filter while looking for a proposed price


def _wait(ui, package, labels, description):
    return ui["wait_for"](package, lambda tree: ui["labelled"](tree, labels), description, 60)


def _press(ui, node):
    ui["tap"](node)
    time.sleep(2)


def _back(ui):
    ui["adb"]("shell", "input", "keyevent", "KEYCODE_BACK")
    time.sleep(2)


def _to_tabs(ui, package):
    """BACK closes sheets and screens until the tab bar is there; BACK on the tabs themselves would leave the app."""
    for _ in range(5):
        if ui["labelled"](ui["nodes"](package), ui["BUSINESS_PROFILE"]) is not None:
            return
        _back(ui)


def _filter_pill(tree, labels):
    """The first node reading a filter label, with or without its count."""
    pattern = re.compile(r"(?:%s)(?: \d+)?\Z" % "|".join(map(re.escape, sorted(labels))))
    return next(
        (node for node in tree if any(pattern.match(line) for line in node.get("content-desc", "").splitlines())),
        None,
    )


def _open_orders(ui, package, filter_labels):
    # Through Today: only a rebuilt order list starts at the top with its filters on screen.
    ui["_tap_tab"](package, ui["BUSINESS_HOME_TAB"], None, "Business home")
    ui["_tap_tab"](package, ui["BUSINESS_ORDERS_TAB"], None, "Business orders")
    _press(ui, ui["wait_for"](package, lambda tree: _filter_pill(tree, filter_labels), "the order filter", 90))


def _order_rows(tree):
    return [node for node in tree if "Z-" in node.get("content-desc", "")]


def _open_row(ui, package, filter_labels, match, description):
    _open_orders(ui, package, filter_labels)
    _press(ui, ui["_swipe_until_found"](package, match, description, attempts=4))


def _open_tagged(ui, package, filter_labels, tag, description):
    _open_row(ui, package, filter_labels, lambda tree: ui["labelled"](tree, tag), description)


def _open_decision(ui, package):
    first = lambda tree: next(iter(_order_rows(tree)), None)
    _open_row(ui, package, FILTER_NEW, first, "a pending order among the new ones")
    _wait(ui, package, DECLINE, "the new-order decision screen")


def _order_new(ui, package, shot):
    _open_decision(ui, package)
    shot("order-new")


def _accept_sheet(ui, package, shot):
    _open_decision(ui, package)
    _press(ui, _wait(ui, package, ACCEPT, "the accept button"))
    _wait(ui, package, ACCEPT_SHEET, "the accept-and-assign sheet")
    shot("order-accept-sheet")


def _decline_sheet(ui, package, shot):
    _open_decision(ui, package)
    _press(ui, _wait(ui, package, DECLINE, "the decline button"))
    _wait(ui, package, DECLINE_SHEET, "the decline reasons")
    shot("order-decline-sheet")


def _replace_specialist(ui, package, shot):
    _open_tagged(ui, package, FILTER_WAITING, TAG_ASSIGNED, "an assigned order")
    _press(ui, _wait(ui, package, CHANGE_MASTER, "the change-specialist button"))

    def sheet(tree):
        # In Kazakh the button reads like the one that opened the sheet: the order screen behind must be gone.
        return ui["labelled"](tree, PICKER_BUTTON) if ui["labelled"](tree, RESCHEDULE) is None else None

    ui["wait_for"](package, sheet, "the specialist sheet", 60)
    time.sleep(3)  # who is free loads after the sheet
    shot("order-replace")


def _reschedule(ui, package, shot):
    _open_tagged(ui, package, FILTER_WAITING, TAG_ASSIGNED, "an assigned order")
    _press(ui, _wait(ui, package, RESCHEDULE, "the reschedule button"))
    _wait(ui, package, RESCHEDULE_SCREEN, "the reschedule screen")
    time.sleep(3)  # the free times load after the screen
    _pick_free_day(ui, package)
    shot("order-reschedule")


def _pick_free_day(ui, package):
    """Today may have no free time left, and the frame shows the time grid: try the following days. Nothing is sent."""
    for index in range(1, 6):
        if ui["labelled"](ui["nodes"](package), SLOTS_NONE) is None:
            return
        days = [node for node in ui["nodes"](package) if DAY_CHIP.match(node.get("content-desc", ""))]
        if index >= len(days):
            return
        _press(ui, days[index])
        time.sleep(3)


def _today(ui, package, shot):
    ui["_tap_tab"](package, ui["BUSINESS_HOME_TAB"], None, "Business home")
    time.sleep(3)  # the day's queue loads after the tab
    shot("today")


def _estimate_row(tree):
    def proposed(node):
        text = node.get("content-desc", "")
        return "₸" in text and any(state in text.lower() for state in ESTIMATE_STATES)

    return next((node for node in tree if proposed(node)), None)


def _open_nth_order(ui, package, filter_labels, index):
    _open_orders(ui, package, filter_labels)
    rows = _order_rows(ui["nodes"](package))
    if index >= len(rows):
        return False
    _press(ui, rows[index])
    return True


def _find_estimate(ui, package):
    """A row with a proposed price on one of the first orders under way or completed; the order stays open."""
    for filter_labels in (FILTER_IN_WORK, FILTER_COMPLETED):
        for index in range(ESTIMATE_TRIES):
            if not _open_nth_order(ui, package, filter_labels, index):
                break
            try:
                return ui["_swipe_until_found"](package, _estimate_row, "an estimate row", attempts=4)
            except RuntimeError:
                _to_tabs(ui, package)
    raise RuntimeError("No order with a price estimate")


def _estimate(ui, package, shot):
    _press(ui, _find_estimate(ui, package))
    _wait(ui, package, ESTIMATE_SCREEN, "the estimate screen")
    shot("order-estimate")


def _open_completion(ui, package):
    _open_tagged(ui, package, FILTER_IN_WORK, TAG_IN_PROGRESS, "an order in progress")
    _press(ui, _wait(ui, package, COMPLETE, "the complete-order button"))
    _wait(ui, package, COMPLETE_SCREEN, "the completion screen")


def _completion(ui, package, shot):
    _open_completion(ui, package)
    shot("order-completion")


def _photo_report(ui, package, shot):
    # The report is reached through the completion screen: its row is the only labelled way in for a running order.
    _open_completion(ui, package)
    _press(ui, ui["_find_in_list"](package, lambda tree: ui["labelled"](tree, PHOTO_REPORT), "the photo report row"))
    _wait(ui, package, PHOTO_SCREEN, "the photo report")
    time.sleep(3)  # thumbnails
    shot("order-photos")


def _cancelled(ui, package, shot):
    def tag(tree):
        # In English the filter reads like the tag; the row's tag is the lower of the two.
        return ui["lowest_labelled"](tree, TAG_CANCELLED) if _order_rows(tree) else None

    _open_row(ui, package, FILTER_CANCELLED, tag, "a cancelled order")
    ui["wait_for"](package, lambda tree: ui["containing"](tree, "№"), "the cancelled order", 60)
    time.sleep(3)  # the chronology
    shot("order-cancelled")


def _dispute(ui, package, shot):
    ui["_tap_tab"](package, ui["BUSINESS_PROFILE"], None, "Business profile")
    entry = lambda tree: ui["labelled"](tree, ui["BUSINESS_DISPUTES"])
    _press(ui, ui["_find_in_list"](package, entry, "the disputes entry"))
    _press(ui, ui["wait_for"](package, lambda tree: ui["containing"](tree, "№"), "a dispute in the list", 60))
    opened = lambda tree: ui["first_found"](*(ui["containing"](tree, title) for title in DISPUTE_TITLES))
    ui["wait_for"](package, opened, "the dispute conversation", 60)
    time.sleep(3)  # messages
    shot("dispute")


STEPS = (
    ("today", _today),
    ("order-new", _order_new),
    ("order-accept-sheet", _accept_sheet),
    ("order-decline-sheet", _decline_sheet),
    ("order-replace", _replace_specialist),
    ("order-reschedule", _reschedule),
    ("order-estimate", _estimate),
    ("order-photos", _photo_report),
    ("order-completion", _completion),
    ("order-cancelled", _cancelled),
    ("dispute", _dispute),
)


def capture(ui, package, screen):
    """Capture every reachable screen to screen(name); a state DEV has no data for is logged and skipped."""
    def shot(name):
        time.sleep(2)
        ui["capture_png"](screen(name))

    for name, step in STEPS:
        with ui["_optional_step"](package, name, screen(name + "-failure")):
            step(ui, package, shot)
            _to_tabs(ui, package)
