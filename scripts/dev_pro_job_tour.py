"""Read-only sweep of the Pro job lifecycle screens (PR-HS-021..054) over the DEV orders that already exist.

A job is picked in Orders by its status; a route only opens screens, sheets and «are you sure» dialogs, takes a picture and
presses Back. Nothing is typed, saved, sent, accepted, declined, called or completed. A status no DEV order is in, and a
step that fails, are reported and skipped. The data chains (dev_estimate_chain, dev_cross_app, the fixtures) make states.
"""
import time
from dataclasses import dataclass

from dev_pro_tour import HOME, ORDERS, _back_to_tabs, _scroll_to_top

# The status tag of an Orders card (jobs statusLabel).
NEW, ACCEPTED, EN_ROUTE, ARRIVED, WORKING = "Новый заказ", "Принят", "В пути", "На месте", "В работе"
DONE, CANCELLED = "Выполнен", "Отменён"

# Special steps; any other step is a label to tap. A label ending with «?» is a dialog title: awaited, never tapped.
CARD = "<client card>"  # the top of the job card opens the client
ADDRESS = "<address>"  # the address opens the map
PRICE = "~Цена и доп. работы"  # «~»: tapped when there is one (on site the estimates are on the job screen itself)
SLIDE = "Нажать вместо свайпа"  # asks before it sends anything
PROPOSE = ("Предложить цену", "Создать новую смету")
MAP_TITLES = ("Открыть в навигаторе", "У адреса нет точки на карте")
ESTIMATE_TAGS = {"На согласовании": "estimate-waiting", "Согласована": "estimate-approved", "Отклонена": "estimate-rejected"}
CARDS = 3  # jobs of one status tried before giving up
BUDGET_SECONDS = 720


@dataclass(frozen=True)
class Route:
    name: str  # screenshot name
    statuses: tuple  # the job statuses the screen can be opened from, tried in this order
    steps: tuple = ()
    marker: tuple = ()  # a line that proves the screen is the expected one; «·» at the end matches a prefix


ON_SITE = (ARRIVED, WORKING)
ROUTES = (
    # The frames with no DEV capture yet come first: the time budget cuts the end of the list.
    Route("problem", (NEW, ACCEPTED, WORKING), ("Возникла проблема",), ("Сообщить о проблеме",)),
    Route("reschedule", (NEW, ACCEPTED), ("Перенести",), ("Запрос переноса",)),
    Route("estimate-editor", ON_SITE, (PRICE, PROPOSE), ("Смета",)),
    Route("estimate-add-line", ON_SITE, (PRICE, PROPOSE, "Добавить позицию"), ("Количество",)),
    Route("photos-before", (WORKING, ARRIVED), ("Фото до и после",), ("До работ ·",)),
    Route("photos-after", (WORKING, ARRIVED), ("Фото до и после",), ("После работ ·",)),
    Route("stages", (WORKING,), ("Этапы и комментарий",), ("Комментарий мастера",)),
    Route("job-completed", (DONE,)),
    Route("job-cancelled", (CANCELLED,), marker=("Вернуться к заказам",)),
    Route("job-new", (NEW,), marker=("Назначен вам",)),
    Route("decline", (NEW,), ("Отказаться",), ("Отказ от назначения",)),
    Route("job-accepted", (ACCEPTED,)),
    Route("confirm-depart", (ACCEPTED,), (SLIDE,), ("Выезжаю?",)),
    Route("job-enroute", (EN_ROUTE,)),
    Route("confirm-arrive", (EN_ROUTE,), (SLIDE,), ("Я на месте?",)),
    Route("job-arrived", (ARRIVED,)),
    Route("confirm-start", (ARRIVED,), (SLIDE,), ("Начать работу?",)),
    Route("job-working", (WORKING,)),
    Route("client", (ACCEPTED, EN_ROUTE, WORKING), (CARD,), ("Звонок и чат идут через платформу. Номера не передаются.",)),
    Route("call-confirm", (ACCEPTED, EN_ROUTE, WORKING), (CARD, "Позвонить"), ("Позвонить клиенту?",)),
    Route("price", (WORKING,), ("Цена и доп. работы",), ("Цена и доп. работы",)),
    Route("completion-review", (WORKING,), (SLIDE, "Работа выполнена?", "Работа выполнена"), ("Завершение работы",)),
    # Last: the native map view can take the emulator down.
    Route("job-map", (NEW,), (ADDRESS,), MAP_TITLES),
)


def _lines(node):
    return [line for attribute in ("text", "content-desc") for line in (node.get(attribute) or "").splitlines()]


def _matching(tree, labels):
    """The nodes with one of the labels as a whole line (a prefix for a label ending with «·»)."""
    def hit(line):
        return any(line.startswith(label) if label.endswith("·") else line == label for label in labels)

    return [node for node in tree if any(hit(line) for line in _lines(node))]


def _first(labels):
    return lambda tree: next(iter(_matching(tree, labels)), None)


def _card_status_line(tree):
    return next((node for node in tree if any(" · №" in line for line in _lines(node))), None)


def _find(walker, package, match, description):
    return walker._find_in_list(package, match, description)


def _open_job(walker, package, status, index):
    """Open the [index]-th job card with [status] from the first screenful of «Все» that has one; False when none."""
    _back_to_tabs(walker, package)
    walker._tap_tab(package, {ORDERS}, None, f"Pro job {status}", 30)
    _scroll_to_top(walker)
    time.sleep(2)
    walker.tap(_find(walker, package, _first(("Все",)), "the «Все» segment"))
    time.sleep(2)
    try:
        _find(walker, package, _first((status,)), f"a job «{status}»")
    except walker.PRO_OPTIONAL_ERRORS:
        return False
    cards = _matching(walker.nodes(package), (status,))
    if index >= len(cards):
        return False
    walker.tap(cards[index])
    time.sleep(2)
    walker.wait_for(package, walker.pro_job_screen, f"Pro job «{status}»", 60)
    time.sleep(3)  # estimates and photos load after the job itself
    return True


def _step(walker, package, step):
    if step == CARD:
        walker.tap_at(_find(walker, package, _card_status_line, "the client card"), 0.3, 0.1)
    elif step == ADDRESS:
        node = _find(walker, package, lambda tree: walker._any_node_contains(tree, "(тестовый адрес)"), "the job address")
        walker.tap_at(node, 0.15, 0.3)  # the left side: a call button stands at the right of the row
        time.sleep(3)
        walker.dismiss_notification_permission()  # the map asks for the location; declining keeps the address map
    elif isinstance(step, str) and step.startswith("~"):
        try:  # a short look further down: the row can be below the fold, and on site there is none
            walker.tap(walker._swipe_until_found(package, _first((step[1:],)), step[1:], attempts=3))
        except walker.PRO_OPTIONAL_ERRORS:
            pass
    elif isinstance(step, str) and step.endswith("?"):
        walker.wait_for(package, _first((step,)), f"the dialog «{step}»", 30)
    else:
        labels = step if isinstance(step, tuple) else (step,)
        walker.tap(_find(walker, package, _first(labels), f"«{labels[0]}»"))
    time.sleep(3)


def _jobs(walker, package, statuses, missing):
    """Each (status, index) that has a job, opened; [missing] remembers the statuses with no job at all."""
    for status in statuses:
        if status in missing:
            continue
        for index in range(CARDS):
            if not _open_job(walker, package, status, index):
                if index == 0:
                    missing.add(status)
                    print(f"Pro job tour: no DEV job «{status}»", flush=True)
                break
            yield status


def _capture_route(walker, package, screen, route, missing):
    """Take the route's screen from the first job that offers it."""
    for _status in _jobs(walker, package, route.statuses, missing):
        try:
            for step in route.steps:
                _step(walker, package, step)
            if route.marker:
                _find(walker, package, _first(route.marker), route.name)
            walker.capture_png(screen(route.name))
            return True
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro job tour: {route.name} not on this job: {walker.redact_log_line(str(error))}", flush=True)
    return False


def _capture_estimates(walker, package, screen, missing):
    """The opened estimate of on-site jobs, one picture per customer answer (waiting, approved, rejected)."""
    done = []
    for _status in _jobs(walker, package, ON_SITE, missing):
        try:
            _step(walker, package, PRICE)
            _step(walker, package, "Открыть смету")
            name = next((n for tag, n in ESTIMATE_TAGS.items() if _matching(walker.nodes(package), (tag,))), None)
            if name and name not in done:
                walker.capture_png(screen(name))
                done.append(name)
        except walker.PRO_OPTIONAL_ERRORS as error:
            print(f"Pro job tour: no estimate on this job: {walker.redact_log_line(str(error))}", flush=True)
        if len(done) == len(ESTIMATE_TAGS):
            break
    return done


def _capture_today(walker, package, screen):
    """«Today» with its current job, named by what the job is doing (PR-HS-029/031/033)."""
    _back_to_tabs(walker, package)
    walker._tap_tab(package, {HOME}, None, "Pro today job", 30)
    _scroll_to_top(walker)
    time.sleep(5)
    tree = walker.nodes(package)
    for labels, name in ((("В пути",), "today-enroute"), (("На месте",), "today-arrived"), (("В работе с",), "today-working")):
        prefix = labels[0] == "В работе с"
        if any(line.startswith(labels[0]) if prefix else line == labels[0] for node in tree for line in _lines(node)):
            walker.capture_png(screen(name))
            return [name]
    return []


def _guarded(walker, name, capture):
    try:
        return capture()
    except walker.PRO_OPTIONAL_ERRORS as error:
        print(f"Pro job tour skipped {name}: {walker.redact_log_line(str(error))}", flush=True)
        return None


def run(walker, package, screen, routes=ROUTES, budget=BUDGET_SECONDS):
    """Visit each route; return the names that were captured."""
    done, missing, deadline = [], set(), time.monotonic() + budget
    plan = [(r.name, lambda r=r: [r.name] if _capture_route(walker, package, screen, r, missing) else []) for r in routes]
    extras = [
        ("today", lambda: _capture_today(walker, package, screen)),
        ("estimates", lambda: _capture_estimates(walker, package, screen, missing)),
    ]
    # «Today» and the estimate answers first; the map stays last.
    for name, capture in extras + plan:
        if time.monotonic() > deadline:
            print(f"Pro job tour stopped at {name}: time budget used", flush=True)
            break
        done += _guarded(walker, name, capture) or []
    _guarded(walker, "return", lambda: _back_to_tabs(walker, package))
    print(f"Pro job tour: captured {len(done)} ({', '.join(done)})", flush=True)
    return done
