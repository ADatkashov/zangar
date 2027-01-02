"""A dispute on an order still in progress (DEV UI E2E, owner decision A1): the client opens it, Control decides it.

Control can decide the dispute left open by the client step or by the Home Services DEV smoke; the order number names it.
Device access comes from the caller. The emulator runs in English; Client is switched to Russian.
"""
import time

import dev_cross_app as chain
from dev_estimate_chain import _find, _tap_scrolled

DISPUTES = {"Disputes & support", "Споры и поддержка", "Даулар және қолдау"}
COMPLETE = {"Complete with an amount", "Завершить с суммой"}
CANCEL = {"Cancel the order", "Отменить заказ"}
SUBMIT = {"Issue the decision", "Вынести решение"}
CONFIRM = {"Confirm", "Подтвердить"}
AMOUNT = "20000"
EXPLANATION = "DEV-UI-check"  # `input text` takes no spaces
# Client: the row of an order in progress, or the dock button when a refused amount makes it the next step.
OPEN_DISPUTE = {"Открыть спор", "Открыть новый спор"}
SEND_DISPUTE = {"Отправить спор"}
DISPUTE_CHAT = {"Переписка по спору", "Открыть переписку"}


def _open_dispute(ui, package, number):
    ui["_tap_tab"](package, ui["CONTROL_MORE"], None, "Control more")
    time.sleep(1)
    ui["tap"](ui["_swipe_drawer_until"](package, lambda tree: ui["labelled"](tree, DISPUTES), "disputes"))
    time.sleep(8)
    ui["tap_at"](chain.find_scrolling(ui, package, number, "the dispute of the order"), 0.5, 0.5)
    ui["wait_for"](package, lambda tree: ui["containing"](tree, number), "the dispute screen", 90)
    time.sleep(6)


def _type_above_submit(ui, package, from_end, text, description):
    """Types into a field of the decision, counted up from the submit button.

    The message composer sits above the form in the same scroll, so a field is never counted from the top.
    """
    def top(node):
        return ui["_bounds_point"](node.get("bounds", ""), 0.5, 0)[1]

    for _ in range(6):
        tree = ui["nodes"](package)
        submit = ui["labelled"](tree, SUBMIT)
        if submit is not None:
            fields = sorted((n for n in tree if n.get("class") == "android.widget.EditText" and top(n) < top(submit)), key=top)
            if len(fields) >= from_end:
                ui["tap"](fields[-from_end])
                time.sleep(1)
                ui["enter"](text)
                time.sleep(1)
                ui["hide_keyboard"]()
                return
        ui["adb"]("shell", "input", "swipe", "540", "1700", "540", "1200", "400")
        time.sleep(2)
    raise RuntimeError(f"Timed out waiting for {description}")


def _decide(ui, package, number, shot, action, amount):
    _open_dispute(ui, package, number)
    shot("1-dispute")
    _tap_scrolled(ui, package, action, "the order action")
    _type_above_submit(ui, package, 1 if amount is None else 2, EXPLANATION, "the explanation")
    if amount is not None:
        _type_above_submit(ui, package, 1, amount, "the order amount")
    shot("2-decision")
    _tap_scrolled(ui, package, SUBMIT, "issue the decision")
    confirm = ui["wait_for"](package, lambda tree: ui["labelled"](tree, CONFIRM), "the confirmation", 60)
    shot("3-confirm")
    ui["tap"](confirm)
    ui["wait_for"](
        package,
        lambda tree: ui["containing"](tree, EXPLANATION) if ui["labelled"](tree, SUBMIT | CONFIRM) is None else None,
        "the decided dispute",
        90,
    )
    if _find(ui, package, SUBMIT, "the decision form", swipes=2) is not None:
        raise RuntimeError("The decision form is still offered after the decision")
    shot("4-decided")


def control_dispute_complete(ui, package, number, shot):
    """The operator upholds the dispute and completes the order for the whole amount."""
    _decide(ui, package, number, shot, COMPLETE, AMOUNT)
    print(f"DEV chain: dispute of order {number} decided in Control: completed", flush=True)


def control_dispute_cancel(ui, package, number, shot):
    """The operator upholds the dispute and cancels the order."""
    _decide(ui, package, number, shot, CANCEL, None)
    print(f"DEV chain: dispute of order {number} decided in Control: cancelled", flush=True)


def client_dispute(ui, package, number, shot):
    """The client disputes an order still in progress and reads the opened thread."""
    ui["_tap_tab"](package, {"Заказы"}, None, "Client orders")
    time.sleep(6)
    ui["tap_at"](chain.find_scrolling(ui, package, number, "the order in Client"), 0.5, 0.2)
    time.sleep(4)
    # An earlier run may have opened it already: then only the thread is left to read.
    if ui["labelled"](ui["nodes"](package), DISPUTE_CHAT) is None:
        _tap_scrolled(ui, package, OPEN_DISPUTE, "the dispute entry of the order")
        field = ui["wait_for"](
            package, lambda tree: next((n for n in tree if n.get("class") == "android.widget.EditText"), None), "the description", 60)
        ui["tap"](field)
        time.sleep(1)
        ui["enter"](EXPLANATION)
        time.sleep(1)
        ui["hide_keyboard"]()
        shot("1-form")
        _tap_scrolled(ui, package, SEND_DISPUTE, "send the dispute")
        ui["wait_for"](package, lambda tree: ui["labelled"](tree, DISPUTE_CHAT), "the opened dispute", 90)
    shot("2-opened")
    _tap_scrolled(ui, package, DISPUTE_CHAT, "the dispute thread")
    ui["wait_for"](package, lambda tree: ui["containing"](tree, EXPLANATION), "the description in the thread", 90)
    shot("3-thread")
    print(f"DEV chain: dispute of order {number} opened in Client", flush=True)


STEPS = {
    "client-dispute": ("client", client_dispute, True),
    "control-dispute-complete": ("control", control_dispute_complete, True),
    "control-dispute-cancel": ("control", control_dispute_cancel, True),
}
