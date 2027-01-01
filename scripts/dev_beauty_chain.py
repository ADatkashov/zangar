"""Cross-app Beauty steps on DEV without the Client app (the Beauty entry is switched off there).

The salon writes a walk-in visit for the fixture specialist, the specialist performs it in Pro, the salon sees it completed.
The fixtures (salon of the Business phone, specialist of the Pro phone) come from `beauty-dev-demo.yml`.
"""
import re
import time

import dev_cross_app as chain

WORKSPACE = {"Beauty", "Красота", "Сұлулық"}
SPECIALIST = "[DEV demo] Ерлан"
SERVICE_MARK = "[DEV demo]"
CALENDAR = {"Calendar", "Календарь", "Күнтізбе", "Schedule", "График", "Кесте"}
BOOKINGS = {"Bookings", "Записи", "Жазбалар"}
ADD_VISIT = {"Add a visit", "Добавить запись", "Жазба қосу"}
ANY_SPECIALIST = {"Any available", "Любой свободный", "Кез келген бос"}
SAVE = {"Save the visit", "Сохранить запись", "Жазбаны сақтау", "Save", "Сохранить", "Сақтау"}
# Completed visits are under the "closed" filter; "Completed" is also the status on a row, so it is not a fallback.
CLOSED = {"Closed", "Закрытые", "Жабылған"}
# Pro runs in Russian, as the sign-in step leaves it.
ACCEPT = {"Принять запись"}
START = {"Начать услугу"}
COMPLETE = {"Завершить услугу"}
COMPLETE_QUESTION = {"Завершить услугу?"}
VISIT_DONE = "Визит завершён."
NUMBER = re.compile(r"BK-\d{6,}")
SLOT = re.compile(r"([01]\d|2[0-3]):[0-5]\d\Z")


def _open_tab(ui, package, labels, description):
    """The Beauty workspace, then one of its bottom tabs; a phone that also works in Home Services opens there first."""
    ui["tap"](ui["wait_for"](package, lambda tree: ui["labelled"](tree, WORKSPACE), "the Beauty workspace switch", 90))
    time.sleep(3)
    ui["_tap_tab"](package, labels, None, description)
    time.sleep(4)


def _slot(tree):
    return next((node for node in tree
                 if any(SLOT.match(line) for line in node.get("content-desc", "").splitlines())), None)


def salon_walk_in(ui, package, number, shot, client=None):
    """A walk-in visit for the fixture specialist at the first free start; prints its BK number for the next steps."""
    client = client or f"QA{int(time.time()) % 1000000}"
    _open_tab(ui, package, CALENDAR, "Beauty calendar")
    ui["tap"](find_below(ui, package, lambda tree: ui["labelled"](tree, ADD_VISIT), "the add-visit button"))
    ui["tap"](ui["wait_for"](package, lambda tree: ui["containing"](tree, SERVICE_MARK), "a demo service", 60))
    time.sleep(2)
    chain._press(ui, package, ANY_SPECIALIST, "the specialist list")
    ui["tap"](ui["wait_for"](package, lambda tree: ui["containing"](tree, SPECIALIST), "the fixture specialist", 60))
    time.sleep(4)
    ui["tap"](find_below(ui, package, _slot, "a free start today (the salon works 09:00-21:00 Almaty)"))
    time.sleep(2)
    ui["tap"](find_below(ui, package, ui["editable"], "the client name field"))
    ui["enter"](client)
    ui["hide_keyboard"]()
    shot("1-walk-in")
    chain._press(ui, package, SAVE, "save the visit")
    # Only the shell has the bottom tabs; the form's own title reads like the calendar button.
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, BOOKINGS), "the calendar again", 90)
    ui["_tap_tab"](package, BOOKINGS, None, "Beauty bookings")
    time.sleep(6)
    card = chain.find_scrolling(ui, package, client, "the saved visit among bookings")
    found = NUMBER.search(card.get("content-desc", ""))
    if not found:
        raise RuntimeError("The saved visit shows no BK number")
    shot("2-booked")
    print(f"DEV Beauty chain: visit {found.group(0)} booked and assigned by the salon", flush=True)


def find_below(ui, package, match, description, swipes=6):
    """The node [match] finds, scrolling the screen down until it is built."""
    for attempt in range(swipes + 1):
        node = match(ui["nodes"](package))
        if node is not None:
            return node
        if attempt < swipes:
            ui["adb"]("shell", "input", "swipe", "540", "1700", "540", "900", "400")
            time.sleep(2)
    raise RuntimeError(f"Timed out waiting for {description}")


def specialist_performs(ui, package, number, shot):
    """The specialist accepts, starts and completes the visit."""
    _open_tab(ui, package, BOOKINGS, "Pro Beauty bookings")
    ui["tap"](chain.find_scrolling(ui, package, number, "the visit in Pro"))
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, ACCEPT | START | COMPLETE), "the visit actions", 60)
    shot("1-visit")
    if ui["labelled"](ui["nodes"](package), ACCEPT) is not None:
        chain._press(ui, package, ACCEPT, "accept the visit")
    if ui["labelled"](ui["nodes"](package), COMPLETE) is None:
        chain._press(ui, package, START, "start the service")
    chain._press(ui, package, COMPLETE, "complete the service")
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, COMPLETE_QUESTION), "the completion question", 60)
    chain._press(ui, package, COMPLETE, "confirm the completion")
    ui["wait_for"](package, lambda tree: ui["containing"](tree, VISIT_DONE), "the completed visit", 90)
    shot("2-completed")
    print(f"DEV Beauty chain: visit {number} completed in Pro", flush=True)


def salon_result(ui, package, number, shot):
    """The salon lists the visit among closed ones."""
    _open_tab(ui, package, BOOKINGS, "Beauty bookings")
    chain._press(ui, package, CLOSED, "closed bookings filter")
    time.sleep(4)
    chain.find_scrolling(ui, package, number, "the visit among completed ones")
    shot("completed")
    print(f"DEV Beauty chain: visit {number} is completed for the salon", flush=True)


# Chain step name -> (the app it drives, what it does, whether it needs the number an earlier step printed).
STEPS = {
    "beauty-walk-in": ("business", salon_walk_in, False),
    "beauty-perform": ("pro", specialist_performs, True),
    "beauty-result": ("business", salon_result, True),
}
