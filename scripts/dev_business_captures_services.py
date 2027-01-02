"""DEV screenshots of the Business hub and the service screens (Figma V3.1 frames 110, 092-096, 098-104).

Read only: forms and sheets are opened and left with BACK. The wizard is filled in but "Publish" is never pressed, the edit
form is never saved and the deactivation sheet is never confirmed. Device access comes from the caller (`ui` is
dev-login-capture's namespace). The caller starts on the signed-in Business app with the tab bar visible.
"""
import re
import time
from functools import partial

# Labels of the app in en, ru and kk (apps/zangar_business/lib/ui/localization).
FILTERS = {"Active", "Активные", "Белсенді", "Inactive", "Неактивные", "Белсенді емес"}
INACTIVE_FILTER = {"Inactive", "Неактивные", "Белсенді емес"}
ADD_SERVICE = {"Add a service", "Добавить услугу", "Қызмет қосу"}
NEXT = {"Next", "Далее", "Келесі"}
PRICE = {"Price, ₸", "Цена, ₸", "Бағасы, ₸"}
BACK_LABELS = {"Back", "Назад", "Артқа"}
STATS_ROW = {"Service statistics", "Статистика услуги", "Қызмет статистикасы"}
STATS_READY = {"Views by day", "Просмотры по дням", "Күн бойынша қаралымдар"}
EDIT_BUTTON = {"Edit service", "Редактировать услугу", "Қызметті өңдеу"}
SAVE_CHANGES = {"Save changes", "Сохранить изменения", "Өзгерістерді сақтау"}
STATUS_ROW = {"Service status", "Статус услуги", "Қызмет мәртебесі"}
STATUS_READY = {"Status changes", "Переходы статуса", "Мәртебе ауысулары", "Open statistics", "Открыть статистику", "Статистиканы ашу"}
# Only offered by an active service, and it asks first. "Activate service" would write at once and is never pressed.
DEACTIVATE = {"Deactivate", "Деактивировать", "Өшіру"}
DEACTIVATE_SHEET = {"Hide this service?", "Скрыть услугу?", "Қызметті жасыру керек пе?"}
CATEGORIES_ROW = {"Service categories", "Категории услуг", "Қызмет санаттары"}
CATEGORIES_TITLE = {"Categories", "Категории", "Санаттар"}
WIZARD_STEP = re.compile(r"(?:Step|Шаг) ([1-5]) (?:of|из) 5|([1-5])-қадам, 5-тен")
SAMPLE_TEXT = "DevShot"
SAMPLE_PRICE = "5000"


def _box(node):
    return [int(value) for value in re.findall(r"\d+", node.get("bounds", ""))]


def _wait_labelled(ui, package, labels, description, seconds=60):
    return ui["wait_for"](package, lambda tree: ui["labelled"](tree, labels), description, seconds)


def _press(ui, package, labels, description):
    ui["tap"](ui["_find_in_list"](package, lambda tree: ui["labelled"](tree, labels), description))
    time.sleep(2)


def _back(ui):
    ui["adb"]("shell", "input", "keyevent", "KEYCODE_BACK")
    time.sleep(2)


def _to_tabs(ui, package, presses=10):
    """BACK until the tab bar shows. An empty dump presses nothing: BACK on a tab root would leave the app."""
    for _ in range(presses):
        tree = ui["nodes"](package)
        if ui["labelled"](tree, ui["BUSINESS_PROFILE"]) is not None:
            return
        if tree:
            _back(ui)
        else:
            time.sleep(2)


def _scroll_top(ui):
    for _ in range(2):
        ui["adb"]("shell", "input", "swipe", "540", "700", "540", "1700", "400")
        time.sleep(1)


def first_card(ui, tree):
    """The top-left named clickable tile, under the search field where there is one: a category card or row.

    The wizard's category step has no search field; the category list has one.
    """
    field = next((node for node in tree if node.get("class") == "android.widget.EditText"), None)
    floor = 0 if field is None else _box(field)[3]
    cards = [
        node
        for node in tree
        if node.get("clickable") == "true" and node.get("content-desc") and _box(node)[1] >= floor and ui["labelled"]([node], NEXT | BACK_LABELS) is None
    ]
    return min(cards, key=lambda node: (_box(node)[1], _box(node)[0]), default=None)


def field_under(ui, tree, labels):
    """The first text field at or below the caption [labels]."""
    caption = ui["labelled"](tree, labels)
    if caption is None:
        return None
    top = _box(caption)[1]
    fields = [node for node in tree if node.get("class") == "android.widget.EditText" and _box(node)[1] >= top]
    return min(fields, key=lambda node: _box(node)[1], default=None)


def service_row(ui, tree):
    """An offer row: it names its price. A DEV fixture offer wins over any other."""
    rows = [node for node in tree if node.get("clickable") == "true" and "₸" in node.get("content-desc", "")]
    fixtures = [node for node in rows if "· DEV" in node.get("content-desc", "")]
    return next(iter(fixtures or rows), None)


def _open_hub(ui, package):
    _to_tabs(ui, package)
    ui["_tap_tab"](package, ui["BUSINESS_PROFILE"], lambda tree: ui["labelled"](tree, ui["BUSINESS_HUB_ROWS"]), "Business hub")
    time.sleep(3)


def _open_services(ui, package):
    _open_hub(ui, package)
    _press(ui, package, ui["BUSINESS_SERVICES_ROW"], "Business services row")
    _wait_labelled(ui, package, FILTERS, "Business services")
    time.sleep(3)


def _open_details(ui, package):
    _open_services(ui, package)
    if service_row(ui, ui["nodes"](package)) is None:  # no active offer: look among the hidden ones
        _press(ui, package, INACTIVE_FILTER, "inactive services filter")
    ui["tap"](ui["wait_for"](package, lambda tree: service_row(ui, tree), "a Business service row", 60))
    _wait_labelled(ui, package, STATS_ROW | EDIT_BUTTON, "service details")
    time.sleep(3)


def wizard_step(tree):
    """The wizard step (1-5) on screen, or None outside the wizard."""
    for node in tree:
        found = WIZARD_STEP.search(node.get("content-desc", "") or node.get("text", ""))
        if found:
            return int(found.group(1) or found.group(2))
    return None


def _fill(ui, package, labels, value, description):
    field = ui["_find_in_list"](package, lambda tree: field_under(ui, tree, labels), description)
    if field.get("text"):
        return
    ui["tap"](field)
    time.sleep(1)
    ui["enter"](value)
    time.sleep(1)
    ui["hide_keyboard"]()


def _choose_category(ui, package):
    ui["tap"](ui["wait_for"](package, lambda tree: first_card(ui, tree), "a wizard category card", 60))
    time.sleep(1)


def empty_field(tree):
    return next((node for node in tree if node.get("class") == "android.widget.EditText" and not node.get("text")), None)


def _fill_details(ui, package):
    # Fill every empty field, screen by screen: a caption can be merged into the form's own node, so it does not
    # say which field is which. "Publish" is never pressed, so the extra optional text goes nowhere.
    for _ in range(3):
        for _ in range(4):
            field = empty_field(ui["nodes"](package))
            if field is None:
                break
            ui["tap"](field)
            time.sleep(1)
            ui["enter"](SAMPLE_TEXT)
            time.sleep(1)
            ui["hide_keyboard"]()
        ui["adb"]("shell", "input", "swipe", "540", "1700", "540", "700", "400")
        time.sleep(1)


# What each wizard step needs before "Next"; all of it stays in the form until "Publish", which is never pressed.
WIZARD_INPUT = {1: _choose_category, 2: _fill_details, 3: lambda ui, package: _fill(ui, package, PRICE, SAMPLE_PRICE, "price field")}


def _wait_step(ui, package, number):
    ui["wait_for"](package, lambda tree: wizard_step(tree) == number, f"wizard step {number}", 60)


def _open_wizard(ui, package):
    _open_services(ui, package)
    _press(ui, package, ADD_SERVICE, "add service button")
    _wait_step(ui, package, 1)


def _reach_wizard_step(ui, package, target):
    current = wizard_step(ui["nodes"](package))
    if current is None or current > target:
        _open_wizard(ui, package)
        current = 1
    for number in range(current, target):
        WIZARD_INPUT.get(number, lambda *_: None)(ui, package)
        ui["tap"](_wait_labelled(ui, package, NEXT, "wizard Next button"))
        _wait_step(ui, package, number + 1)
    WIZARD_INPUT.get(target, lambda *_: None)(ui, package)
    _scroll_top(ui)


def _details_screen(ui, package, entry, ready, description):
    _open_details(ui, package)
    _press(ui, package, entry, description + " entry")
    _wait_labelled(ui, package, ready, description)
    time.sleep(3)


def _categories(ui, package):
    _open_services(ui, package)
    _press(ui, package, CATEGORIES_ROW, "service categories row")
    _wait_labelled(ui, package, CATEGORIES_TITLE, "service categories")
    ui["wait_for"](package, lambda tree: first_card(ui, tree), "category rows", 60)
    time.sleep(2)


def _category_services(ui, package):
    _categories(ui, package)
    # Rows are sorted by offer count, so the first one is the most populated.
    ui["tap"](ui["wait_for"](package, lambda tree: first_card(ui, tree), "a category row", 60))
    _wait_labelled(ui, package, ADD_SERVICE, "category services")
    time.sleep(3)


STEPS = (
    ("business-hub", _open_hub),
    ("service-add-category", partial(_reach_wizard_step, target=1)),
    ("service-add-description", partial(_reach_wizard_step, target=2)),
    ("service-add-price", partial(_reach_wizard_step, target=3)),
    ("service-add-photo", partial(_reach_wizard_step, target=4)),
    ("service-add-review", partial(_reach_wizard_step, target=5)),
    ("service-statistics", partial(_details_screen, entry=STATS_ROW, ready=STATS_READY, description="service statistics")),
    ("service-edit", partial(_details_screen, entry=EDIT_BUTTON, ready=SAVE_CHANGES, description="service edit form")),
    ("service-status", partial(_details_screen, entry=STATUS_ROW, ready=STATUS_READY, description="service status")),
    ("service-deactivation", partial(_details_screen, entry=DEACTIVATE, ready=DEACTIVATE_SHEET, description="deactivation sheet")),
    ("service-categories", _categories),
    ("service-category-services", _category_services),
)


def capture(ui, package, screen):
    """Each screenshot is optional: a failed one is logged, captured and the tour goes on from the tab bar."""
    for name, reach in STEPS:
        done = False
        with ui["_optional_step"](package, name, screen(name + "-failure")):
            reach(ui, package)
            ui["capture_png"](screen(name))
            done = True
        if not done:
            _to_tabs(ui, package)
    _to_tabs(ui, package)
