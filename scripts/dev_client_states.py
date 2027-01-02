"""Client screens that need particular DEV data (ZANGAR-HOME-SERVICES fixtures, 2027-01-02). Screens are only opened.

«client-order-states» opens the order waiting for payment and the one with an estimate to answer: nothing is paid,
approved or rejected. «client-empty» signs in the client without orders: its empty order tabs, and the registration form
a client without a name is offered (after sign-in or on the first Profile visit), which is captured and never submitted.
"""
import time
from types import SimpleNamespace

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
    print(f"Client without orders: captured {len(tour.seen)} ({', '.join(tour.seen)})", flush=True)


STEPS = {"client-empty": ("client", empty, False), "client-order-states": ("client", order_states, False)}
