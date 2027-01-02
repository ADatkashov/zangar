"""Client screens that need particular DEV data or a step of their own (ZANGAR-HOME-SERVICES fixtures, 2027-01-02). Screens are only opened.

«client-order-states» opens the order waiting for payment and the one with an estimate to answer: nothing is paid,
approved or rejected. «client-empty» signs in the client without orders: its empty order tabs, and the registration form
a client without a name is offered (after sign-in or on the first Profile visit), which is captured and never submitted; then it signs out. «client-support-attach» attaches a generated picture to a support
request that is not sent.
"""
import tempfile
import time
from pathlib import Path
from types import SimpleNamespace

import dev_client_photo
import dev_client_tour

ACCOUNTS = {"client-empty": "+77019990008"}
# The registration form's button (regCreate), before and after the switch to Russian.
REGISTRATION = {"Создать аккаунт", "Create account", "Аккаунт жасау"}
TABS = (("active", "Активные"), ("done", "Выполненные"), ("cancelled", "Отменённые"))
# capture name, order number, row on the order screen, text of the opened screen
ORDERS = (
    ("payment", "Z-100246", "Оплатить заказ", "Оплата заказа"),
    ("estimate", "Z-100245", "Согласовать смету", "смет"),
)


def _tour(ui, package):
    folder = ui["splash_output"].parent
    return dev_client_tour.Tour(SimpleNamespace(**ui), package, folder / "client-home.png")


def _open_order(tour, number):
    """The order may wait in the active or the completed list."""
    for _name, label in TABS[:2]:
        tour.tab("Заказы")
        tour.open(label)
        node = tour.find(number, scrolls=3)
        if node is not None:
            tour.h.tap(node)
            time.sleep(4)
            return
    raise RuntimeError(f"order {number} is not in the lists")


def order_states(ui, package, number, shot):
    time.sleep(8)
    tour = _tour(ui, package)
    for name, order, row, title in ORDERS:
        def action(name=name, order=order, row=row, title=title):
            _open_order(tour, order)
            try:
                tour.visit(name, row, title, gone="История заказа")
            finally:
                tour.back()

        tour.step(name, action)
    print(f"Client order states: captured {len(tour.seen)} ({', '.join(tour.seen)})", flush=True)


def support_attachment(ui, package, number, shot):
    """The new request form with a photo attached (52:47010). «Отправить» is never pressed."""
    time.sleep(8)
    tour = _tour(ui, package)
    h = tour.h
    with tempfile.TemporaryDirectory() as folder:
        local = Path(folder) / "zangar-avatar.png"
        local.write_bytes(dev_client_photo.picture())
        h.adb("push", str(local), dev_client_photo.PICTURE)
    h.adb("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", dev_client_photo.PICTURE)

    def attach():
        tour.tab("Профиль")
        for row in ("Поддержка", "Создать обращение", "Прикрепить файлы", "алере"):  # the last one: «из галереи»
            tour.open(row)
        dev_client_photo._pick(h)
        time.sleep(10)
        tour.shot("support-create-attached")

    try:
        tour.step("support-attachment", attach)
    finally:
        h.adb("shell", "rm", "-f", dev_client_photo.PICTURE)
    print(f"Client support attachment: captured {len(tour.seen)}", flush=True)


def _open_master(h, package):
    """A seeded master's screen, through the catalog search (the way the new-screens capture takes)."""
    h.tap(h.wait_for(package, lambda tree: h.labelled(tree, h.CLIENT_SERVICES_TAB), "Services tab", 90))
    h.open_client_catalog(package)
    h.tap(h.wait_for(package, h.editable, "catalog search field"))
    h.enter("faucet")  # an empty query is not submitted; ASCII only through adb
    time.sleep(1)
    h.adb("shell", "input", "keyevent", "KEYCODE_ENTER")
    h.wait_for(package, lambda tree: h.containing(tree, "Найдено"), "search results", 90)
    h.tap(h.wait_for(package, lambda tree: h.labelled(tree, {"Очистить поиск"}), "clear search query", 60))  # the cleared query lists every master
    time.sleep(3)
    h.tap(h.wait_for(package, lambda tree: h.tightest(tree, "Мастера"), "Masters tab", 60))
    h.hide_keyboard()
    h.tap(h.wait_for(package, lambda tree: h.containing(tree, "Ерлан"), "demo master", 60))


def _open_favorite_masters(tour):
    """Profile → «Избранное» → «Мастера»."""
    h = tour.h
    for _ in range(4):  # the search screen keeps the tab bar, so one tap on «Профиль» may not leave it
        if h.labelled(h.nodes(tour.package), {"Главная"}) is not None and h.containing(h.nodes(tour.package), "Найдено") is None:
            break
        tour.back()
    h._tap_tab(tour.package, {"Профиль"}, lambda tree: h.labelled(tree, {"Избранное"}), "Client profile")
    tour.open("Избранное")
    tour.open("Мастера")


def favorite_master(ui, package, number, shot):
    """The «Мастера» tab of favorites (022): the demo master is marked if needed, captured there and removed again.

    The heart is a toggle, so the tab is read first: a mark left by an earlier run is captured, not switched off.
    """
    time.sleep(8)
    tour = _tour(ui, package)
    h = tour.h

    def action():
        _open_favorite_masters(tour)
        time.sleep(3)
        if h.containing(h.nodes(package), "Ерлан") is None:
            tour.back()
            _open_master(h, package)
            h.tap(h.wait_for(package, lambda tree: h.labelled(tree, {"Избранное"}), "master heart", 60))
            time.sleep(3)
            _open_favorite_masters(tour)
        tour.expect("Ерлан", "favorite-masters")
        tour.open("Убрать")
        time.sleep(3)

    tour.step("favorite-masters", action)
    print(f"Client favorite master: captured {len(tour.seen)}", flush=True)


def passkeys(ui, package, number, shot):
    """Security with the passkey list (CL-HS-039): «Добавить Passkey» is offered only with a screen lock, so the
    throwaway emulator gets one. Nothing is registered."""
    time.sleep(8)
    tour = _tour(ui, package)
    tour.h.enable_screen_lock()

    def action():
        tour.tab("Профиль")
        tour.open("Настройки")
        tour.open("Безопасность")
        time.sleep(5)
        tour.shot("security-passkeys")
        tour.open("Мои Passkey")
        time.sleep(5)
        tour.shot("passkey-list")

    tour.step("passkeys", action)
    print(f"Client passkeys: captured {len(tour.seen)}", flush=True)


SKELETON_FRAMES = 8


def skeleton(ui, package, number, shot):
    """Home while its data is still loading (CL-HS-051): the emulator's network is slowed, never cut, then restored."""
    time.sleep(8)
    adb, output = ui["adb"], ui["splash_output"]
    try:
        # The console throttles only the mobile network, so Wi-Fi is off for the measurement.
        adb("shell", "svc", "wifi", "disable")
        adb("emu", "network", "speed", "gsm")
        adb("emu", "network", "delay", "gprs")
        time.sleep(5)
        adb("shell", "am", "force-stop", package)
        adb("shell", "am", "start", "-n", f"{package}/.MainActivity", "--activity-clear-task")
        for frame in range(1, SKELETON_FRAMES + 1):
            ui["capture_png"](output.with_name(f"{output.stem}-skeleton-{frame}{output.suffix}"))
            time.sleep(2)
    finally:
        adb("emu", "network", "speed", "full")
        adb("emu", "network", "delay", "none")
        adb("shell", "svc", "wifi", "enable")
    print(f"Client skeleton: {SKELETON_FRAMES} frames", flush=True)


def _sign_out(tour):
    """The synthetic account without orders leaves the emulator's session: the signed-out screen (52:53749)."""
    tour.tab("Профиль")
    tour.open("Настройки")
    tour.open("Выйти из аккаунта")
    tour.h.tap(tour.h.wait_for(tour.package, lambda tree: tour.h.labelled(tree, {"Выйти"}), "sign-out confirmation", 30))
    time.sleep(8)
    tour.shot("signed-out")


def empty(ui, package, number, shot):
    time.sleep(8)
    tour = _tour(ui, package)
    offered = tour.h.labelled(tour.h.nodes(package), REGISTRATION) is not None
    if offered:
        tour.shot("registration")
        tour.back()
    tour.step("empty-home", lambda: (tour.tab("Главная"), tour.shot("empty-home")))  # closing the form leaves Profile

    def orders():
        tour.tab("Заказы")
        for name, label in TABS:
            tour.open(label)
            tour.shot(f"empty-orders-{name}")

    def registration():
        tour.tab("Профиль")
        tour.expect("Создать аккаунт", "registration")
        tour.back()

    tour.step("empty-orders", orders)
    if not offered:
        tour.step("registration", registration)
    tour.step("signed-out", lambda: _sign_out(tour))
    print(f"Client without orders: captured {len(tour.seen)} ({', '.join(tour.seen)})", flush=True)


STEPS = {"client-passkeys": ("client", passkeys, False), "client-skeleton": ("client", skeleton, False), "client-favorite-master": ("client", favorite_master, False), "client-support-attach": ("client", support_attachment, False), "client-empty": ("client", empty, False), "client-order-states": ("client", order_states, False)}
