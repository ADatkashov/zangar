"""Control decides a dispute on an order still in progress (DEV UI E2E, owner decision A1): complete it or cancel it.

The dispute is left open by the Home Services DEV smoke; the order number names it. Device access comes from the caller.
The emulator runs in English.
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
# The labels above the two fields of the decision; the screen has a message composer above the form too.
EXPLANATION_LABEL = "Explanation for the client and the company"
AMOUNT_LABEL = "Whole order amount"
EXPLANATION = "DEV-UI-check"  # `input text` takes no spaces


def _open_dispute(ui, package, number):
    ui["_tap_tab"](package, ui["CONTROL_MORE"], None, "Control more")
    time.sleep(1)
    ui["tap"](ui["_swipe_drawer_until"](package, lambda tree: ui["labelled"](tree, DISPUTES), "disputes"))
    time.sleep(8)
    ui["tap_at"](chain.find_scrolling(ui, package, number, "the dispute of the order"), 0.5, 0.5)
    ui["wait_for"](package, lambda tree: ui["containing"](tree, number), "the dispute screen", 90)
    time.sleep(6)


def _type_under(ui, package, label, text, description):
    """Types into the first field at or below [label], scrolling until both are built."""
    def top(node):
        return ui["_bounds_point"](node.get("bounds", ""), 0.5, 0)[1]

    for _ in range(6):
        tree = ui["nodes"](package)
        heading = ui["containing"](tree, label)
        if heading is not None:
            below = [node for node in tree if node.get("class") == "android.widget.EditText" and top(node) >= top(heading)]
            if below:
                ui["tap"](min(below, key=top))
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
    _type_under(ui, package, EXPLANATION_LABEL, EXPLANATION, "the explanation")
    if amount is not None:
        _type_under(ui, package, AMOUNT_LABEL, amount, "the order amount")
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


STEPS = {
    "control-dispute-complete": ("control", control_dispute_complete, True),
    "control-dispute-cancel": ("control", control_dispute_cancel, True),
}
