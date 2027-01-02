"""Cross-app Home Services steps for the final amount: an order priced "from" is completed only after the client
approved the amount the specialist proposed (owner decision 2026-12-31).

`pro-estimate` takes the assigned order to the customer and proposes the amount, `client-approve` approves it; then
`verify_pro_lifecycle` with the same order number completes the job.
"""
import time

import dev_cross_app as chain

# Both apps run in Russian, as the sign-in step leaves them.
PROPOSE = {"Предложить цену", "Создать новую смету"}
WAITING = "Ожидаем ответ клиента"
ADD_LINE = {"Добавить позицию"}
SAVE_LINE = {"Сохранить позицию"}
SEND = {"Отправить клиенту"}
REVIEW_ESTIMATE = {"Согласовать смету"}
APPROVE = {"Подтвердить смету"}
LINE_TITLE = "Work"  # ASCII: typed through adb
AMOUNT = "9000"


def _find(ui, package, labels, description, swipes=4):
    """The labelled node, scrolling down until a lazy list builds it; None when it is not there."""
    for attempt in range(swipes + 1):
        found = ui["labelled"](ui["nodes"](package), labels)
        if found is not None:
            return found
        if attempt < swipes:
            ui["adb"]("shell", "input", "swipe", "540", "1700", "540", "900", "400")
            time.sleep(2)
    return None


def _tap_scrolled(ui, package, labels, description):
    found = _find(ui, package, labels, description)
    if found is None:
        raise RuntimeError(f"Timed out waiting for {description}")
    ui["tap"](found)
    time.sleep(2)


def _advance(ui, package):
    """One primary action of the job (accept, depart, arrive), confirmed the way its screen asks for."""
    action = ui["wait_for"](package, ui["pro_primary_action"], "the next action of the job", 90)
    if ui["labelled"](ui["nodes"](package), ui["PRO_SLIDE_ALTERNATIVE"]) is not None:
        ui["pro_slide"](package, action)
    else:
        accepted_at_once = ui["labelled"]([action], ui["PRO_ACCEPT_LABEL"]) is not None
        ui["tap"](action)
        time.sleep(2)
        if not accepted_at_once:
            ui["tap"](ui["wait_for"](package, lambda tree: ui["labelled"](tree, ui["PRO_CONFIRM_LABELS"]), "the confirmation", 60))
        else:
            confirm = ui["labelled"](ui["nodes"](package), ui["PRO_CONFIRM_LABELS"])
            if confirm is not None:
                ui["tap"](confirm)
    time.sleep(4)


def _type_into(ui, package, pick, text, description):
    def field(tree):
        inputs = [node for node in tree if node.get("class") == "android.widget.EditText"]
        return inputs[pick] if inputs else None

    ui["tap"](ui["wait_for"](package, field, description, 60))
    time.sleep(1)
    ui["enter"](text)
    time.sleep(1)
    ui["hide_keyboard"]()


def pro_estimate(ui, package, number, shot):
    """The specialist takes the job to the customer and proposes the final amount."""
    ui["_tap_tab"](package, {"Заказы"}, None, "Pro orders")
    time.sleep(6)
    ui["tap_at"](chain.find_scrolling(ui, package, number, "the job in Pro"), 0.5, 0.2)
    ui["wait_for"](package, lambda tree: ui["containing"](tree, number), "the job screen", 90)
    shot("1-job")
    for _ in range(4):  # accept, depart, arrive, and one more look
        if _find(ui, package, PROPOSE, "the price button") is not None:
            break
        _advance(ui, package)
    _tap_scrolled(ui, package, PROPOSE, "the price button")
    _tap_scrolled(ui, package, ADD_LINE, "add a line")
    _type_into(ui, package, 0, LINE_TITLE, "the line title")
    _type_into(ui, package, -1, AMOUNT, "the line price")
    shot("2-line")
    _tap_scrolled(ui, package, SAVE_LINE, "save the line")
    _tap_scrolled(ui, package, SEND, "send the estimate")
    ui["wait_for"](package, lambda tree: ui["containing"](tree, number), "the job after sending", 90)
    if _find(ui, package, {WAITING}, "the waiting estimate") is None:
        raise RuntimeError("Timed out waiting for the waiting estimate")
    shot("3-waiting")
    print(f"DEV chain: estimate for order {number} sent in Pro", flush=True)


def client_approve(ui, package, number, shot):
    """The client approves the proposed amount."""
    ui["_tap_tab"](package, {"Заказы"}, None, "Client orders")
    time.sleep(6)
    ui["tap_at"](chain.find_scrolling(ui, package, number, "the order in Client"), 0.5, 0.2)
    review = _find(ui, package, REVIEW_ESTIMATE, "the estimate of the order")
    if review is None:
        raise RuntimeError("Timed out waiting for the estimate of the order")
    ui["tap_at"](review, 0.15, 0.5)  # the button fills only the left of the card its node spans
    time.sleep(2)
    shot("1-estimate")
    _tap_scrolled(ui, package, APPROVE, "approve the estimate")
    # The estimate then opens without its buttons and with no «approved» mark (run 53168546020).
    ui["wait_for"](package, lambda tree: ui["labelled"](tree, {"Смета"}) is not None and ui["labelled"](tree, APPROVE) is None, "the approved estimate", 90)
    shot("2-approved")
    print(f"DEV chain: order {number} final amount approved in Client", flush=True)


STEPS = {
    "pro-estimate": ("pro", pro_estimate, True),
    "client-approve": ("client", client_approve, True),
}
