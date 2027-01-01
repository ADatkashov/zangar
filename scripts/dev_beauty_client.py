"""DEV tour of Beauty in the Client app.

`--client-tour beauty` is read only: home, catalog, the demo salon, one service and the free times; the booking button is never pressed.
`--client-tour beauty-book` goes on to book one free time at the demo salon with the synthetic Client.
"""
import re
import time

MARK = "[DEV demo]"
ENTRY = "Красота"
CATALOG = "Найдено:"  # the result count, shown once the salons have loaded
SALON = "Инфо"  # the last tab of a salon page
PRICE = "₸"
CHOOSE_TIME = "Выбрать время"
TIMES = "Когда вам удобно?"
BOOK = "Записаться"
CONFIRM_TITLE = "Подтверждение записи"
CONFIRM = "Подтвердить запись"
CREATED = "Запись отправлена в салон"
TIME = re.compile(r"^\d{1,2}:\d{2}$")


def choose_service(t, scrolls=4):
    """Tap the first demo service: its row has a price, the salon's own name above it does not. Only fills the draft."""
    for _ in range(scrolls):
        for node in t.h.nodes(t.package):
            label = node.get("content-desc", "")
            if MARK in label and PRICE in label:
                t.h.tap(node)
                time.sleep(3)
                return
        t.swipe()
    raise RuntimeError("no priced demo service on the salon page")


def choose_time(t):
    """The first free time offered on the day the screen opens with."""
    for _ in range(3):
        for node in t.h.nodes(t.package):
            if TIME.match(node.get("content-desc", "").strip()):
                t.h.tap(node)
                time.sleep(2)
                return
        t.swipe()
    t.h.label_dump(t.package)
    raise RuntimeError("no free time on the day the picker opens with")


def book_it(t):
    choose_time(t)
    t.open(BOOK)
    t.expect(CONFIRM_TITLE, "beauty-confirm")
    t.open(CONFIRM)
    t.expect(CREATED, "beauty-booked")


def beauty_book(t):
    beauty(t, book=True)


def beauty(t, book=False):
    t.tab("Главная")

    def walk():
        t.open(ENTRY)
        t.expect(CATALOG, "beauty-catalog")
        t.open(MARK)  # the demo salon's card
        t.expect(SALON, "beauty-salon", gone=CATALOG)
        choose_service(t)
        t.expect(CHOOSE_TIME, "beauty-service")
        t.open(CHOOSE_TIME)
        t.expect(TIMES, "beauty-times")
        if book:
            book_it(t)
        if book:
            t.tab("Главная")  # the new visit sits deeper than the read-only walk
            return
        for _ in range(3):
            t.back()
        time.sleep(1)

    t.step("beauty", walk)
