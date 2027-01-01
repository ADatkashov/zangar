"""Pro days off on DEV: add one far future day and delete it again, through the real screens.

The day is the 15th of next month (Asia/Almaty). A period left by a failed run is deleted first, so the step repeats.
"""
import datetime as dt
import time

ADD = {"Добавить период"}
SAVE = {"Сохранить"}
NEXT_MONTH = {"Следующий месяц"}
DELETE_TITLE = "Удалить период?"
DELETE = {"Удалить"}
MONTHS = ("января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря")


def target(now):
    """The day, as its calendar cell is named and as its row in the list is titled."""
    year, month = (now.year + 1, 1) if now.month == 12 else (now.year, now.month + 1)
    row = f"15 {MONTHS[month - 1]}"
    return f"{row} {year}", row if year == now.year else f"{row} {year}"


def _wait(ui, package, labels, description):
    return ui["wait_for"](package, lambda tree: ui["labelled"](tree, labels), description, 60)


def _delete(ui, package, row, shot):
    ui["tap"](_wait(ui, package, {row}, "the period row"))
    _wait(ui, package, {DELETE_TITLE}, "the delete confirmation")
    if shot:
        shot("confirm")
    ui["tap"](_wait(ui, package, DELETE, "the delete button"))
    ui["wait_for"](
        package,
        lambda tree: ui["labelled"](tree, ADD) is not None and ui["labelled"](tree, {row}) is None,
        "the list without the period",
        60,
    )


def add_and_remove(ui, package, number, shot):
    day, row = target(dt.datetime.now(dt.timezone(dt.timedelta(hours=5))))
    ui["_tap_tab"](package, ui["PRO_SCHEDULE_TAB"], None, "Pro schedule")
    ui["tap"](ui["_swipe_until_found"](package, lambda tree: ui["labelled"](tree, ui["PRO_TIME_OFF_ROW"]), "Pro days off row"))
    _wait(ui, package, ADD, "the days off list")
    time.sleep(3)
    if ui["labelled"](ui["nodes"](package), {row}) is not None:
        _delete(ui, package, row, None)
    shot("list")
    ui["tap"](_wait(ui, package, ADD, "the add button"))
    ui["tap"](_wait(ui, package, NEXT_MONTH, "the next month arrow"))
    ui["tap"](_wait(ui, package, {day}, "the calendar day"))
    time.sleep(2)
    shot("picked")
    ui["tap"](_wait(ui, package, SAVE, "the save button"))
    ui["wait_for"](
        package,
        lambda tree: ui["labelled"](tree, ADD) is not None and ui["labelled"](tree, {row}) is not None,
        "the saved period in the list",
        60,
    )
    shot("added")
    _delete(ui, package, row, shot)
    shot("removed")
    print(f"DEV days off: added and removed {day} in the Pro app", flush=True)


STEPS = {"pro-time-off": ("pro", add_and_remove, False)}
