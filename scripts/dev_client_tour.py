"""Read-only DEV tour of the signed-in Client screens (used by dev-login-capture.py --client-tour).

Screens are only opened: nothing is confirmed, sent, paid, cancelled or deleted. A step that cannot reach its screen is
reported and skipped, so one missing fixture does not lose the rest of the run. `h` is the capture script module: it
provides the adb/UI-tree helpers.
"""
import re
import time

import dev_beauty_client

TABS = ("Главная", "Сервисы", "Заказы", "Профиль")


def _first(match, tree, text):
    """The node [match] finds for [text], or for the first of several labels (a screen renames its rows between builds)."""
    for label in (text,) if isinstance(text, str) else text:
        node = match(tree, label)
        if node is not None:
            return node
    return None


class Tour:
    def __init__(self, h, package, output):
        self.h, self.package, self.output = h, package, output
        self.seen, self.skipped = [], []

    def shot(self, name):
        self.h.capture_png(self.output.with_name(self.output.stem.replace("-home", "-" + name) + self.output.suffix))
        self.seen.append(name)

    def back(self):
        self.h.adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(2)

    def swipe(self, up=False):
        start, end = ("700", "1700") if up else ("1700", "700")
        self.h.adb("shell", "input", "swipe", "540", start, "540", end, "400")
        time.sleep(1)

    def find(self, text, scrolls=4):
        """Smallest node containing [text]: looks down the list first, then back up (lists keep their position)."""
        for up, count in ((False, scrolls), (True, scrolls * 2)):
            for _ in range(count):
                node = _first(self.h.tightest, self.h.nodes(self.package), text)
                if node is not None:
                    return node
                self.swipe(up)
        return None

    def open(self, text):
        node = self.find(text)
        if node is None:
            raise RuntimeError(f"no '{text}' on this screen")
        self.h.tap(node)
        time.sleep(3)

    def expect(self, text, name, gone=None):
        """Capture once [text] shows; [gone] names text of the previous screen when [text] is on it too."""
        def ready(tree):
            if gone is not None and self.h.containing(tree, gone) is not None:
                return None
            return _first(self.h.containing, tree, text)

        self.h.wait_for(self.package, ready, name, 45)
        time.sleep(2)
        self.shot(name)

    def return_to_tabs(self):
        """The capture taps the Home tab after a tour; a pushed screen (Settings) has no bottom bar."""
        for _ in range(4):
            if self.h.labelled(self.h.nodes(self.package), {"Главная"}) is not None:
                return
            self.back()

    def tab(self, label):
        for _ in range(6):
            node = self.h.labelled(self.h.nodes(self.package), {label})
            if node is not None:
                self.h.tap(node)
                time.sleep(3)
                return
            self.back()
        raise RuntimeError(f"tab {label} not reachable")

    def step(self, name, action):
        try:
            action()
        except RuntimeError as error:
            self.skipped.append(name)
            print(f"Client tour: {name} skipped: {error}", flush=True)
            self.h.label_dump(self.package)  # what was on the screen instead

    def visit(self, name, row, title, backs=1, gone=None):
        """Open [row], capture once [title] shows, go back."""
        def action():
            self.open(row)
            try:
                self.expect(title, name, gone)
            finally:
                for _ in range(backs):
                    self.back()
        self.step(name, action)


def _managed_order(t):
    """First active order: history, then the reschedule and cancel sheets, closed without confirming."""
    t.tab("Заказы")
    t.shot("orders-active")
    pending = t.h.containing(t.h.nodes(t.package), "Ожидает подтверждения")  # only it can still be moved or cancelled
    t.open("Ожидает подтверждения" if pending is not None else "Z-")
    t.expect("История заказа", "order-history")
    for name, option, title in (("reschedule", "Изменить дату и время", "Новая дата"), ("cancel", "Отменить заказ", ("Вернуться к заказу", "Оставить заказ"))):
        def action(option=option, title=title, name=name):
            t.open("Изменить или отменить заказ")
            t.visit(name, option, title)
        t.step(name, action)
    t.back()


# Label on the order history screen -> (capture name, text that proves the screen opened).
COMPLETED_ENTRIES = (
    ("Результат работ", "work-result", "Результат работ"),
    ("Открыть переписку", "dispute-details", "Детали спора"),
    ("Оценить мастера", "review", "Оцените мастера"),
    ("Оплатить заказ", "payment", "Оплата заказа"),
    ("Согласовать смету", "estimate", "смет"),
    ("Сообщить о проблеме", "dispute-open", "Открытие спора"),
)


def _completed_orders(t, limit=6):
    """Walk completed orders until every entry was captured once (each one exists only on some orders)."""
    t.tab("Заказы")
    t.open("Выполненные")
    visited, missing = set(), list(COMPLETED_ENTRIES)
    while missing and len(visited) < limit:
        number, node = None, None
        for _ in range(5):
            for candidate in t.h.nodes(t.package):
                found = re.search(r"Z-\d+", candidate.get("text", "") + candidate.get("content-desc", ""))
                if found and found.group(0) not in visited:
                    number, node = found.group(0), candidate
                    break
            if node is not None:
                break
            t.swipe()
        if node is None:
            break
        visited.add(number)
        t.h.tap(node)
        time.sleep(4)
        for entry in list(missing):
            row, name, title = entry
            if t.find(row, scrolls=3) is not None:
                before = len(t.seen)
                t.visit(name, row, title, gone="История заказа")
                if len(t.seen) > before:
                    missing.remove(entry)
        t.back()
    for _row, name, _title in missing:
        t.skipped.append(name)
        print(f"Client tour: {name} skipped: no completed order offers it", flush=True)


def orders(t):
    t.tab("Главная")
    t.shot("home-tab")
    t.step("orders-active", lambda: _managed_order(t))
    t.step("orders-completed", lambda: _completed_orders(t))


def profile(t):
    t.tab("Профиль")
    t.shot("profile")
    t.visit("favorites", "Избранное", "Избранное")
    t.visit("notification-center", "Уведомления", "Уведомления", gone="Избранное")  # CL-HS-018, not the settings of 069
    payments = ("Способы оплаты", "История платежей")  # the row and its screen follow the saved-cards setting
    t.visit("payment-methods", payments, payments)

    def addresses():
        t.open("Мои адреса")
        t.expect("Мои адреса", "addresses")
        t.back()
    t.step("addresses", addresses)
    t.visit("my-reviews", "Мои отзывы", "Мои отзывы")
    t.visit("edit-profile", "+7 701", "Редактировать профиль")


def _open_settings(t):
    t.tab("Профиль")
    t.open("Настройки")
    t.expect("Настройки", "settings")


# The CI emulator does not survive one long run, so each of these parts is a short separate login.
def settings_screens(t):
    def screens():
        _open_settings(t)
        t.visit("notifications", "Уведомления", "Уведомления")
        t.visit("language", "Язык", "Язык")
        t.visit("privacy", "Конфиденциальность", "Политика конфиденциальности")
        t.back()  # Android Back from Settings must land on the profile, not close the app
        t.expect("Мои отзывы", "profile-after-back")
    t.step("settings", screens)


def account(t):
    def screens():
        _open_settings(t)
        t.visit("theme", "Тема", "Тема")
    t.step("account", screens)


# Its own login: the CI emulator has crashed when these followed the theme screen in one run.
def sessions(t):
    def screens():
        _open_settings(t)

        t.h.enable_screen_lock()

        def security():  # since #1460 the devices are on the security hub, not a settings row of their own
            t.open("Безопасность")
            t.expect("Безопасность", "security-hub")
            t.visit("passkeys", "Passkey", "Passkey")
            t.back()
        t.step("security", security)

        def logout():
            t.open("Выйти из аккаунта")
            t.expect("Выйти", "logout-dialog")
            t.back()  # closes the dialog; the session stays signed in
        t.step("logout-dialog", logout)
    t.step("sessions", screens)


def support(t):
    def screens():
        t.tab("Профиль")
        t.open("Поддержка")
        t.expect("Мои обращения", "support")
        t.visit("support-create", "Создать обращение", "Создать обращение")
        if t.h.containing(t.h.nodes(t.package), "Мои обращения") is None:
            t.back()  # the first Back only closed the keyboard
        if t.h.containing(t.h.nodes(t.package), "Мои обращения") is None:
            raise RuntimeError("support hub lost after the create form")
        t.open("Мои обращения")
        t.expect("Мои обращения", "appeals")
        t.visit("appeal-details", ("Ожидает ответа", "Есть ответ", "Открыто"), "Обращение")
    t.step("support", screens)

    def add_address():
        t.tab("Профиль")
        t.open("Мои адреса")
        t.h.wait_for(t.package, lambda tree: t.h.containing(tree, "Адреса хранятся"), "the address list", 45)
        time.sleep(3)  # the button moves when the saved addresses arrive
        t.visit("add-address", "Добавить адрес", "Указать на карте")  # a row of the form; its field labels are not in the tree
    t.step("add-address", add_address)


def services(t):
    """The V3.1 frames no other part reaches: services hub, one category page and the order history screen."""
    def hub():
        t.tab("Сервисы")
        t.h.wait_for(t.package, t.h.services_search_card, "services-hub", 45)
        time.sleep(2)
        t.shot("services-hub")

    def category():
        t.tab("Главная")
        t.open("Сантехника")
        try:
            # «Кран, розетка…» is the Home search hint: it goes away once the category page covers Home.
            t.expect("Сантехника", "category", gone="Кран, розетка")
        finally:
            t.back()

    def history():
        t.tab("Заказы")
        t.open("Z-")
        try:
            t.open("История заказа")
            try:
                # The screen is titled like the row that opens it; only the order page has the manage button.
                t.expect("История заказа", "history", gone="Изменить или отменить заказ")
            finally:
                t.back()
        finally:
            t.back()

    for name, action in (("services-hub", hub), ("category", category), ("history", history)):
        t.step(name, action)


def home(t, frames=10):
    """The whole Home, screen by screen, in both themes."""
    t.tab("Главная")
    for theme, night in (("light", "no"), ("dark", "yes")):
        t.h.adb("shell", "cmd", "uimode", "night", night)
        time.sleep(10)  # content comes from the API and pictures from storage
        for _ in range(frames):
            t.swipe(up=True)
        previous = None
        for number in range(1, frames + 1):
            time.sleep(2)
            visible = [(n.get("text", ""), n.get("content-desc", ""), n.get("bounds", "")) for n in t.h.nodes(t.package)]
            if visible == previous:
                break  # the end of the list
            previous = visible
            t.shot(f"home-{theme}-{number}")
            t.swipe()


PARTS = {"services": services, "home": home, "orders": orders, "profile": profile, "settings": settings_screens, "account": account, "sessions": sessions, "support": support,
         "beauty": dev_beauty_client.beauty, "beauty-book": dev_beauty_client.beauty_book}


def run(h, package, output, part):
    h.adb("shell", "cmd", "uimode", "night", "no")
    tour = Tour(h, package, output)
    PARTS[part](tour)
    tour.return_to_tabs()
    print(f"Client tour {part}: captured {len(tour.seen)} ({', '.join(tour.seen)}); skipped {', '.join(tour.skipped) or 'none'}", flush=True)
    if not tour.seen:
        raise RuntimeError("Client tour captured nothing")
