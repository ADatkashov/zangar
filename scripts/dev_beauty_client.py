"""Read-only DEV tour of Beauty in the Client app (`--client-tour beauty`).

Home, catalog, the demo salon, one service and the free times. The booking button is never pressed.
"""
import time

MARK = "[DEV demo]"
ENTRY = "Красота"
CATALOG = "Салоны и мастера"
CHOOSE_TIME = "Выбрать время"
TIMES = "Когда вам удобно?"


def beauty(t):
    t.tab("Главная")

    def walk():
        t.open(ENTRY)
        t.expect(CATALOG, "beauty-catalog")
        t.open(MARK)  # the demo salon's card
        t.expect("Услуги", "beauty-salon", gone=CATALOG)
        t.open(MARK)  # its first service; choosing it only fills the draft on the phone
        t.expect(CHOOSE_TIME, "beauty-service")
        t.open(CHOOSE_TIME)
        t.expect(TIMES, "beauty-times")
        for _ in range(3):
            t.back()
        time.sleep(1)

    t.step("beauty", walk)
