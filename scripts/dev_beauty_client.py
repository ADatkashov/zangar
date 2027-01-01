"""Read-only DEV tour of Beauty in the Client app (`--client-tour beauty`).

Home, catalog, the demo salon, one service and the free times. The booking button is never pressed.
"""
import time

MARK = "[DEV demo]"
ENTRY = "Красота"
CATALOG = "Найдено:"  # the result count, shown once the salons have loaded
SALON = "Инфо"  # the last tab of a salon page
PRICE = "₸"
CHOOSE_TIME = "Выбрать время"
TIMES = "Когда вам удобно?"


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


def beauty(t):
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
        for _ in range(3):
            t.back()
        time.sleep(1)

    t.step("beauty", walk)
