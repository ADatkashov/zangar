"""Cross-app UI E2E on DEV: one order is placed in Client, dispatched in Business, performed in Pro and checked in Client.

The steps share the order number. Device access comes from the caller (`ui` is dev-login-capture's namespace), so this
module holds only what each app has to show and do.
"""
import re
import time

ORDER_NUMBER = re.compile(r"(Z|BK)-\d{6,}\Z")

# Business runs in the emulator's locale (English) unless a capture switches it; Client and Pro are switched to Russian.
CONFIRM = {"Подтвердить", "Confirm", "Растау"}
# A pending order opens as its own screen: accept or decline, then back to the queue.
NEW_ORDER = {"Новый заказ", "New order", "Жаңа тапсырыс"}
ACCEPT_SHEET = {"Принять заказ", "Accept order", "Тапсырысты қабылдау"}
ASSIGN_AFTER_ACCEPT = {"Назначить исполнителя", "Assign executor", "Assign specialist", "Орындаушыны тағайындау"}
ASSIGN = {"Назначить мастера", "Assign specialist", "Шебер тағайындау"}
REPLACE = {"Заменить мастера", "Replace specialist", "Шеберді ауыстыру"}
CLIENT_DONE_TAB = {"Завершённые"}
CLIENT_CANCELLED_TAB = {"Отменённые"}
CANCEL = {"Отменить заказ", "Cancel order", "Тапсырысты болдырмау"}
CANCEL_QUESTION = {"Отменить заказ?", "Cancel this order?", "Тапсырысты болдырмау керек пе?"}
CANCEL_CONFIRM = {"Отменить заказ", "Cancel order", "Болдырмау"}
CANCELLED_ORDER = {"Отменённый заказ", "Cancelled order", "Болдырылған тапсырыс"}
# The synthetic DEV specialist the Pro fixture phone signs in as (dev_device_fixtures.py).
SPECIALIST = "Ерлан"


def order_number(value):
    if not ORDER_NUMBER.match(value or ""):
        raise RuntimeError("This step needs the order number of the chain, e.g. Z-100123")
    return value


def find_scrolling(ui, package, fragment, description, swipes=10):
    """The node naming [fragment], scrolling a lazy list down until it is built."""
    for attempt in range(swipes + 1):
        node = ui["containing"](ui["nodes"](package), fragment)
        if node is not None:
            return node
        if attempt < swipes:
            ui["adb"]("shell", "input", "swipe", "540", "1700", "540", "900", "400")
            time.sleep(2)
    raise RuntimeError(f"Timed out waiting for {description}")


def lowest(ui, tree, labels):
    """The bottom-most node with one of the labels: a screen title and its action button read the same."""
    found = [node for node in tree if ui["labelled"]([node], labels) is not None]
    return max(found, key=lambda node: ui["_bounds_point"](node.get("bounds", ""), 0.5, 0.5)[1], default=None)


def _press(ui, package, labels, description, seconds=60):
    ui["tap"](ui["wait_for"](package, lambda tree: lowest(ui, tree, labels), description, seconds))
    time.sleep(2)


def _open_business_order(ui, package, number):
    ui["_tap_tab"](package, ui["BUSINESS_ORDERS_TAB"], None, "Business orders")
    time.sleep(6)
    ui["tap_at"](find_scrolling(ui, package, number, "the order in the Business queue"), 0.5, 0.2)
    # The matched title is the classification: a second dump may come back empty and lose it.
    titles = {title + number for title in ui["BUSINESS_ORDER_TITLES"]} | NEW_ORDER

    def match(tree):
        title = ui["labelled"](tree, titles)
        return None if title is None else (title, lowest(ui, tree, ACCEPT_SHEET))

    return ui["wait_for"](package, match, "Business order details", 60)


def _accept(ui, package, button):
    """Tap the button seen together with the title: the countdown of a new order makes later dumps come back empty."""
    if button is None:
        _press(ui, package, ACCEPT_SHEET, "accept the new order")
        return
    ui["tap"](button)
    time.sleep(2)


def business_cancel(ui, package, number, shot):
    """The company cancels the client's order; a pending one is accepted first, only then can it be cancelled."""
    title, accept = _open_business_order(ui, package, number)
    if ui["labelled"]([title], NEW_ORDER) is not None:
        _accept(ui, package, accept)
        _open_business_order(ui, package, number)
    shot("1-before-cancel")
    _press(ui, package, CANCEL, "cancel the order")
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, CANCEL_QUESTION), "the cancel question", 60)
    shot("2-question")
    _press(ui, package, CANCEL_CONFIRM, "confirm the cancellation")
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, CANCELLED_ORDER), "the cancelled order", 90)
    shot("3-cancelled")
    print(f"DEV chain: order {number} cancelled in Business", flush=True)


def business_dispatch(ui, package, number, shot):
    """Confirm the client's order and assign the DEV specialist through the Business UI."""
    def open_order():
        return _open_business_order(ui, package, number)

    title, accept = open_order()
    shot("1-order")
    if ui["labelled"]([title], NEW_ORDER) is not None:
        _accept(ui, package, accept)
        shot("2-accepted")
        open_order()
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, CONFIRM | ASSIGN | REPLACE), "Business order actions", 60)
    if ui["labelled"](ui["nodes"](package), REPLACE) is None:
        if ui["labelled"](ui["nodes"](package), CONFIRM) is not None:
            _press(ui, package, CONFIRM, "confirm the order")
            _press(ui, package, ACCEPT_SHEET, "accept sheet")
            shot("2-accepted")
            _press(ui, package, ASSIGN_AFTER_ACCEPT, "assign from the accepted screen")
        else:
            _press(ui, package, ASSIGN, "assign the specialist")
        ui["tap"](ui["wait_for"](package, lambda tree: ui["containing"](tree, SPECIALIST), "DEV specialist in the picker", 60))
        time.sleep(2)
        shot("3-picker")
        _press(ui, package, ASSIGN, "confirm the specialist")
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, REPLACE), "the order with its specialist", 90)
    shot("4-assigned")
    print(f"DEV chain: order {number} confirmed and assigned in Business", flush=True)


def _client_lists(ui, package, number, tab, state, shot):
    ui["_tap_tab"](package, {"Заказы"}, None, "Client orders")
    _press(ui, package, tab, f"{state} orders tab")
    time.sleep(4)
    find_scrolling(ui, package, number, f"the order among {state} ones")
    shot(state)
    print(f"DEV chain: order {number} is {state} in Client", flush=True)


def client_result(ui, package, number, shot):
    """The finished order is listed among the client's completed orders."""
    _client_lists(ui, package, number, CLIENT_DONE_TAB, "completed", shot)


def client_cancelled(ui, package, number, shot):
    """The order the company cancelled is listed among the client's cancelled orders."""
    _client_lists(ui, package, number, CLIENT_CANCELLED_TAB, "cancelled", shot)


# Chain step name -> (the app it drives, what it does, whether it needs the number an earlier step printed).
STEPS = {
    "business-dispatch": ("business", business_dispatch, True),
    "business-cancel": ("business", business_cancel, True),
    "client-result": ("client", client_result, True),
    "client-cancelled": ("client", client_cancelled, True),
}
