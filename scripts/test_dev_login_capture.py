import inspect
import re
import os
import runpy
import unittest
from unittest import mock
from pathlib import Path
from unittest.mock import patch
from xml.etree import ElementTree

capture_script = runpy.run_path(str(Path(__file__).with_name("dev-login-capture.py")))
capture = capture_script["capture"]
signed_in = capture_script["signed_in"]
challenge_button = capture_script["challenge_button"]
business_code_title = capture_script["business_code_title"]
filter_logcat = capture_script["filter_logcat"]


class DeviceCaptureTest(unittest.TestCase):
    def test_business_code_screen_is_recognised_by_its_title_only(self):
        for stdout, expected in ((b"Enter the code\nSent to +7", True), (b"Sign in to your business account", False)):
            from types import SimpleNamespace

            ocr = SimpleNamespace(returncode=0, stdout=stdout)
            with patch.object(business_code_title.__globals__["subprocess"], "run", return_value=ocr):
                self.assertIs(business_code_title(b"png"), expected)

    def test_challenge_button_finds_the_client_violet_gradient_cta(self):
        from io import BytesIO
        from types import SimpleNamespace

        from PIL import Image, ImageDraw

        image = Image.new("RGB", (1080, 2400), (248, 245, 255))
        draw = ImageDraw.Draw(image)
        for x in range(40, 1040):  # horizontal gradient like the real Continue button
            t = (x - 40) / 1000
            draw.line([(x, 1255), (x, 1380)], fill=(int(72 + 38 * t), int(8 + 37 * t), int(229 + 26 * t)))
        buffer = BytesIO()
        image.save(buffer, "PNG")
        ocr = SimpleNamespace(returncode=0, stdout=b"Code sent to")
        with patch.object(challenge_button.__globals__["subprocess"], "run", return_value=ocr):
            point = challenge_button(buffer.getvalue())
        self.assertIsNotNone(point)
        self.assertEqual(point[0], 540)
        self.assertTrue(1255 <= point[1] <= 1380)
        with patch.object(challenge_button.__globals__["subprocess"], "run", return_value=SimpleNamespace(returncode=0, stdout=b"Welcome")):
            self.assertIsNone(challenge_button(buffer.getvalue()))

    def test_client_catalog_opens_through_the_v31_hub_search_card(self):
        for hint in ("Найти услугу или мастера", "Что нужно сделать?"):
            opened, tapped = [], []

            def wait(package, find, what, seconds=0):
                hub = [{"text": "Сантехника"}, {"content-desc": hint}]
                found = find(hub + ([{"class": "android.widget.EditText"}] if opened else []))
                self.assertIsNotNone(found, what)
                return found

            helper = capture_script["open_client_catalog"]
            fakes = {"wait_for": wait, "nodes": lambda package: [], "tap": lambda node: (tapped.append(node), opened.append(1))}
            with mock.patch.dict(helper.__globals__, fakes):
                helper("pkg")
            self.assertEqual([n["content-desc"] for n in tapped], [hint])

    def test_primary_pixel_accepts_the_v31_button_and_its_gradient(self):
        primary = capture_script["_primary_pixel"]
        self.assertTrue(primary((76, 50, 191)))
        self.assertTrue(primary((98, 68, 201)))
        self.assertFalse(primary((235, 232, 250)))

    def test_primary_pixel_accepts_the_design_v2_button(self):
        primary = capture_script["_primary_pixel"]
        self.assertTrue(primary((69, 45, 182)))
        self.assertFalse(primary((248, 245, 255)))

    def test_pro_orders_ready_reads_segment_chips(self):
        ready = capture_script["pro_orders_ready"]
        chip = ElementTree.fromstring('<hierarchy><node content-desc="Все&#10;3"/></hierarchy>')
        other = ElementTree.fromstring('<hierarchy><node content-desc="Заказы"/></hierarchy>')
        self.assertTrue(ready(list(chip)))
        self.assertFalse(ready(list(other)))

    def test_checkout_opens_the_catalog_and_scrolls_to_the_faucet_card(self):
        opener = capture_script["open_faucet_from_catalog"]
        trees = [[], [ElementTree.Element("node", {"content-desc": "Замена кухонного смесителя · DEV"})]]
        taps, commands = [], []
        catalogs = []
        with patch.dict(opener.__globals__, {
            "wait_for": lambda *args, **kwargs: "button",
            "open_client_catalog": catalogs.append,
            "nodes": lambda package: trees.pop(0),
            "tap": taps.append,
            "adb": lambda *args, **kwargs: commands.append(args),
        }), patch.object(opener.__globals__["time"], "sleep"):
            opener("kz.zangar.zangar_client")
        self.assertEqual(catalogs, ["kz.zangar.zangar_client"])
        self.assertEqual(len(commands), 1)
        self.assertEqual(taps[-1].get("content-desc"), "Замена кухонного смесителя · DEV")

    def test_checkout_searches_for_a_demo_service_without_a_category(self):
        opener = capture_script["open_faucet_from_catalog"]
        field = ElementTree.Element("node", {"class": "android.widget.EditText", "bounds": "[54,275][1026,420]"})
        card = ElementTree.Element("node", {"content-desc": "Замена кухонного смесителя · DEV"})
        trees, commands = [[field], [card]], []
        with patch.dict(opener.__globals__, {
            "wait_for": lambda *args, **kwargs: "tab",
            "open_client_catalog": lambda package: None,
            "nodes": lambda package: trees.pop(0),
            "tap": lambda node: None,
            "adb": lambda *args, **kwargs: commands.append(args),
        }), patch.object(opener.__globals__["time"], "sleep"):
            opener("kz.zangar.zangar_client")
        self.assertEqual(commands, [("shell", "input", "text", "DEV")])

    def test_completed_order_opens_above_its_button_sized_node(self):
        opener = capture_script["open_completed_order"]
        taps, fractions = [], []
        with patch.dict(opener.__globals__, {
            "adb": lambda *args, **kwargs: taps.append(args[-2:]),
            "tap_at": lambda node, fx, fy: fractions.append((fx, fy)),
        }):
            opener("Z-100001", ElementTree.Element("node", {"bounds": "[94,1100][986,1224]"}))
            opener("Z-100002", ElementTree.Element("node", {"bounds": "[54,764][1026,1264]"}))
        self.assertEqual(taps, [("540", "900")])
        self.assertEqual(fractions, [(0.5, 0.2)])

    def test_sign_in_shape_carries_no_screen_text(self):
        shape = capture_script["sign_in_shape"]
        tree = [ElementTree.Element("node", {"class": "android.widget.EditText", "text": "123456"})]
        self.assertEqual(shape(tree, "control"), {"nodes": 1, "home": False, "profile": False, "sign_in_button": False, "text_field": True})

    def test_dispute_hunt_skips_a_clipped_card(self):
        pick = capture_script["_dispute_hunt_target"]
        tree = [ElementTree.Element("node", {"content-desc": name, "bounds": bounds}) for name, bounds in
                (("Z-100087", "[53,296][1028,483]"), ("Z-100085", "[53,500][1028,1000]"), ("Z-100001", "[94,1100][986,1224]"))]
        self.assertEqual(pick(tree, set())[0], "Z-100085")
        self.assertEqual(pick(tree, {"Z-100085"})[0], "Z-100001")
        self.assertIsNone(pick(tree[:1], set()))

    def test_landing_requires_navigation_and_hides_auth(self):
        tree = ElementTree.fromstring(
            """<hierarchy>
              <node content-desc="Home&#10;Tab 1 of 4"/>
              <node text="Profile"/>
            </hierarchy>"""
        )
        self.assertTrue(signed_in(list(tree), "client"))
        self.assertFalse(signed_in(list(tree)[:1], "client"))
        ElementTree.SubElement(tree, "node", {"text": "Sign in"})
        self.assertFalse(signed_in(list(tree), "client"))

    def test_wait_for_accepts_a_leaf_accessibility_node(self):
        node = ElementTree.Element("node", {"text": "Услуги"})
        wait_for = capture_script["wait_for"]
        with patch.dict(wait_for.__globals__, {"nodes": lambda _: [node]}):
            self.assertIs(wait_for("client", lambda tree: tree[0], "Services tab", 1), node)

    def test_phone_entry_matches_the_fixture_number(self):
        field = ElementTree.Element(
            "node", {"class": "android.widget.EditText", "text": "+7 701 999 00 01"}
        )
        check = capture_script["phone_is_entered"]
        self.assertTrue(check([field], "+77019990001"))
        self.assertFalse(check([field], "+77019990002"))
        national = ElementTree.Element(
            "node", {"class": "android.widget.EditText", "text": "701 999 00 01"}
        )
        self.assertTrue(check([national], "+77019990001"))
        self.assertFalse(check([national], "+77019990002"))

    def test_business_locale_switches_to_known_android_locales(self):
        # --business-locale maps to (Android locale tag, orders-tab label proving the re-render).
        self.assertEqual(
            capture_script["BUSINESS_LOCALES"],
            {"ru": ("ru-RU", "Заказы"), "kk": ("kk-KZ", "Тапсырыстар")},
        )
        self.assertIn("Сводка за сегодня", capture_script["BUSINESS_TODAY_TITLES"])
        self.assertIn("Бүгінгі қорытынды", capture_script["BUSINESS_TODAY_TITLES"])
        self.assertEqual(
            capture_script["BUSINESS_TODAY_ORDERS"],
            {"Orders today", "Заказы сегодня", "Бүгінгі тапсырыстар"},
        )
        # Order screens name the order by its number.
        self.assertEqual(capture_script["BUSINESS_ORDER_TITLES"], ("№Z-",))
        self.assertIn("Әзірге өтінім жоқ", capture_script["BUSINESS_EMPTY_ORDERS"])

    def test_walker_labels_are_the_ones_the_apps_ship(self):
        """A renamed tab or button fails here instead of on the emulator."""
        apps = Path(__file__).parents[1] / "apps"

        def shipped(app, key):
            texts = "".join(p.read_text(encoding="utf-8") for p in (apps / app / "lib" / "ui" / "localization").glob("*.dart"))
            return set(re.findall(rf"^\s*'{key}': '([^']*)',", texts, re.MULTILINE))

        for app, key, constant in (
            ("zangar_business", "v2Today", "BUSINESS_HOME_TAB"),
            ("zangar_pro", "reviewsEmptyTitle", "PRO_REVIEWS_EMPTY"),
            ("zangar_pro", "reviewsRow", "PRO_REVIEWS_ROW"),
            ("zangar_pro", "settings", "PRO_SETTINGS_ROW"),
            ("zangar_pro", "notificationsTitle", "PRO_NOTIFICATIONS_ROW"),
            ("zangar_pro", "scheduleWeek", "PRO_SCHEDULE_READY"),
            ("zangar_business", "companyTitle", "BUSINESS_COMPANY_ROW"),
            ("zangar_business", "companySaveChanges", "BUSINESS_COMPANY_SAVE"),
            ("zangar_business", "employeeProfile", "BUSINESS_EMPLOYEE_TITLE"),
            ("zangar_business", "hubTeamAnalytics", "BUSINESS_TEAM_ANALYTICS_ROW"),
            ("zangar_business", "workScheduleTitle", "BUSINESS_EMPLOYEE_SCHEDULE_ROW"),
            ("zangar_business", "employeeActivityTitle", "BUSINESS_ACTIVITY_CALENDAR"),
            ("zangar_business", "activityWeek", "BUSINESS_ACTIVITY_READY"),
            ("zangar_business", "companyEdit", "BUSINESS_COMPANY_EDIT"),
            ("zangar_pro", "tabCalendar", "PRO_SCHEDULE_TAB"),
            ("zangar_pro", "tabHome", "PRO_HOME_TAB"),
        ):
            with self.subTest(key=key):
                self.assertEqual(shipped(app, key), capture_script[constant])
        # The Business profile tab is renamed to the hub title; both names are accepted.
        self.assertLessEqual(shipped("zangar_business", "tabProfile"), capture_script["BUSINESS_PROFILE"])
        self.assertLessEqual(shipped("zangar_business", "hubTitle"), capture_script["BUSINESS_PROFILE"])
        hub = (apps / "zangar_business/lib/shell/profile_screen.dart").read_text(encoding="utf-8")
        self.assertIn(f"identifier: '{capture_script['BUSINESS_SETTINGS_ID']}'", hub)
        for key in ("tabProblems", "tabIndicators"):
            constant = (capture_script["CONTROL_INDICATORS"] if key == "tabIndicators"
                        else dict(capture_script["CONTROL_SECTIONS"])["problems"])
            with self.subTest(app="zangar_control", key=key):
                self.assertEqual(shipped("zangar_control", key), constant)
        self.assertLessEqual(shipped("zangar_control", "tabToday"), capture_script["HOME_LABELS"]["control"])
        self.assertLessEqual(shipped("zangar_control", "tabBusiness"),
                             dict(capture_script["CONTROL_SECTIONS"])["business"])
        self.assertLessEqual(shipped("zangar_control", "tabMore"), capture_script["CONTROL_MORE"])
        # The Client is driven in Russian only; its Russian table comes first.
        client = "".join(p.read_text(encoding="utf-8") for p in sorted((apps / "zangar_client/lib").rglob("*.dart")))
        self.assertIn({re.search(r"'tabCatalog': '([^']*)'", client).group(1)}, [capture_script["CLIENT_SERVICES_TAB"]])
        ratings = shipped("zangar_pro", "a11yRating")
        self.assertEqual(len(ratings), 3)
        for template in ratings:
            with self.subTest(rating=template):
                self.assertIsNotNone(capture_script["PRO_RATING_LABEL"].fullmatch(template.replace("{n}", "4,8")))
        card = (apps / "zangar_business/lib/ui/order_rows.dart").read_text(encoding="utf-8")
        self.assertIn(f"identifier: canCall ? '{capture_script['BUSINESS_CALL_CUSTOMER_ID']}' : null", card)

    def test_missing_secret_stops_before_running_adb(self):
        with patch.dict(os.environ, {}, clear=True), patch("subprocess.run") as adb:
            with self.assertRaisesRegex(RuntimeError, "DEV_TEST_LOGIN_CODE"):
                capture("client", Path("app.apk"), Path("shot.png"))
            adb.assert_not_called()

    def test_favorite_checks_the_first_visible_service(self):
        tree = ElementTree.fromstring(
            """<hierarchy>
              <node content-desc="Избранное" checkable="true" checked="false"/>
              <node content-desc="Избранное" checkable="true" checked="true"/>
            </hierarchy>"""
        )
        favorite_control = capture_script["favorite_control"]
        self.assertEqual(favorite_control(list(tree), "false"), (tree[0],))
        self.assertIsNone(favorite_control(list(tree), "true"))

    def test_payable_completed_card_skips_priced_reviewed_and_unpriced_unreviewed(self):
        tree = ElementTree.fromstring(
            """<hierarchy>
              <node text="Заказ № Z-1" bounds="[0,0][100,20]"/>
              <node text="Прочистка сифона · DEV" bounds="[0,20][100,40]"/>
              <node text="Итоговая стоимость: 2 500 ₸" bounds="[0,40][100,60]"/>
              <node text="Заказ № Z-2" bounds="[0,100][100,120]"/>
              <node text="Замена розетки · DEV" bounds="[0,120][100,140]"/>
              <node text="Оценить мастера" bounds="[0,140][100,160]"/>
              <node text="Заказ № Z-3" bounds="[0,200][100,220]"/>
              <node text="Замена кухонного смесителя · DEV" bounds="[0,220][100,240]"/>
              <node text="Итоговая стоимость: 2 500 ₸" bounds="[0,240][100,260]"/>
              <node text="Оценить мастера" bounds="[0,260][100,280]"/>
            </hierarchy>"""
        )
        payable_completed_card = capture_script["payable_completed_card"]
        self.assertIs(payable_completed_card(list(tree)), tree[7])

    def test_pro_primary_action_matches_each_lifecycle_label(self):
        pro_primary_action = capture_script["pro_primary_action"]
        for label in ("Принять заказ", "Выезжаю", "Я на месте", "Начать работу", "Работа выполнена"):
            tree = ElementTree.fromstring(
                f"""<hierarchy><node text="Заказ"/><node text="{label}"/></hierarchy>"""
            )
            self.assertIs(pro_primary_action(list(tree)), tree[1], label)
        tree = ElementTree.fromstring("""<hierarchy><node text="Отказаться"/></hierarchy>""")
        self.assertIsNone(pro_primary_action(list(tree)))

    def test_pro_first_job_finds_the_dev_marker_title(self):
        tree = ElementTree.fromstring(
            """<hierarchy>
              <node text="Заказы"/>
              <node text="Замена розетки · DEV"/>
              <node text="Прочистка сифона · DEV"/>
            </hierarchy>"""
        )
        self.assertIs(capture_script["pro_first_job"](list(tree)), tree[1])
        self.assertIsNone(capture_script["pro_first_job"]([tree[0]]))
        merged = ElementTree.fromstring(
            """<hierarchy><node content-desc="Замена розетки · DEV&#10;10 дек"/></hierarchy>"""
        )
        self.assertIs(capture_script["pro_first_job"](list(merged)), merged[0])

    def test_pro_first_job_prefers_an_unfinished_job(self):
        tree = ElementTree.fromstring(
            """<hierarchy>
              <node content-desc="Прочистка сифона · DEV&#10;Выполнен"/>
              <node content-desc="Замена розетки · DEV&#10;Назначен"/>
            </hierarchy>"""
        )
        self.assertIs(capture_script["pro_first_job"](list(tree)), tree[1])
        self.assertIs(capture_script["pro_first_job"]([tree[0]]), tree[0])

    def test_pro_map_titles_match_the_app_strings(self):
        strings = (Path(__file__).parent.parent / "apps/zangar_pro/lib/ui/localization/customer.dart").read_text(encoding="utf-8")
        titles = {re.search(rf"'{key}': '([^']+)'", strings).group(1) for key in ("buildRoute", "mapNoPoint")}
        self.assertEqual(titles, capture_script["PRO_MAP_TITLES"])

    def test_pro_confirm_labels_match_the_app_strings(self):
        strings = (Path(__file__).parent.parent / "apps/zangar_pro/lib/ui/localization/job_actions.dart").read_text(encoding="utf-8")
        keys = ("accept", "departConfirmButton", "arriveConfirmButton", "startConfirmButton", "confirm")
        labels = {re.search(rf"'{key}': '([^']+)'", strings).group(1) for key in keys}
        self.assertEqual(labels, capture_script["PRO_CONFIRM_LABELS"])
        estimates = (Path(__file__).parent.parent / "apps/zangar_pro/lib/ui/localization/estimates.dart").read_text(encoding="utf-8")
        finish = re.search(r"'finishAction': '([^']+)'", estimates).group(1)
        self.assertEqual({finish}, capture_script["PRO_FINISH_SLIDE"])

    def test_pro_action_labels_match_the_job_action_bar(self):
        ui = Path(__file__).parent.parent / "apps/zangar_pro/lib/ui"
        strings = "".join((ui / f"localization/{name}.dart").read_text(encoding="utf-8") for name in ("job_actions", "dashboard"))
        bar = (ui / "job_action_bar.dart").read_text(encoding="utf-8")
        # Every step, completion included, is slid and named after the action itself.
        self.assertIn("label: s[next.name]", bar)
        self.assertIn("next == JobAction.complete ? onAction(next) : onSlide(next)", bar)
        keys = ("accept", "depart", "arrive", "start", "complete")

        def ru(key):
            return re.search(rf"'{key}': '([^']+)'", strings).group(1)

        self.assertEqual({ru(key) for key in keys}, capture_script["PRO_ACTION_LABELS"])
        self.assertEqual({ru("accept")}, capture_script["PRO_ACCEPT_LABEL"])
        self.assertEqual({ru("complete")}, capture_script["PRO_COMPLETE_LABEL"])
        self.assertEqual({ru("todaySlideAlternative")}, capture_script["PRO_SLIDE_ALTERNATIVE"])

    def test_pro_job_screen_is_recognised_by_a_fixed_or_numbered_title(self):
        ui = Path(__file__).parent.parent / "apps/zangar_pro/lib/ui"
        sources = "".join(p.read_text(encoding="utf-8") for p in [ui / "strings.dart", *(ui / "localization").glob("*.dart")])
        numbered = re.findall(r"'orderNumberTitle': '([^']+)'", sources)
        self.assertEqual(3, len(numbered))
        for title in [t.replace("{n}", "Z-100042") for t in numbered] + re.findall(r"'activeOrderTitle': '([^']+)'", sources):
            node = ElementTree.fromstring(f'<node content-desc="{title}"/>')
            self.assertIs(capture_script["pro_job_screen"]([node]), node, title)
        card = ElementTree.fromstring('<node content-desc="Замена розетки · DEV&#10;Заказ №Z-1"/>')
        self.assertIsNone(capture_script["pro_job_screen"]([card]))

    def test_pro_slide_drags_across_the_control(self):
        calls = []
        script = capture_script["pro_slide"].__globals__
        real = script["adb"]
        script["adb"] = lambda *args, **kwargs: calls.append(args)
        try:
            capture_script["pro_slide"]("pkg", ElementTree.fromstring('<node bounds="[0,100][1000,180]"/>'))
        finally:
            script["adb"] = real
        self.assertEqual([("shell", "input", "swipe", "80", "140", "970", "140", "600")], calls)

    def test_first_found_keeps_a_leaf_element(self):
        leaf = ElementTree.fromstring('<node text="Выберите дату"/>')
        self.assertFalse(len(leaf))  # a leaf is falsy to `or`, which lost the checkout date field
        self.assertIs(capture_script["first_found"](leaf, None), leaf)
        self.assertIs(capture_script["first_found"](None, leaf), leaf)
        self.assertIsNone(capture_script["first_found"](None, None))

    def test_the_address_field_is_not_the_screen_title_of_the_same_text(self):
        def tree(title):
            return ElementTree.fromstring(
                f"""<hierarchy>
                  <node text="{title}" bounds="[200,100][800,160]"/>
                  <node text="Улица и дом" bounds="[50,900][400,940]"/>
                  <node content-desc="Укажите адрес" bounds="[50,950][1000,1060]"/>
                </hierarchy>"""
            ).findall("node")

        for title in ("Адрес выполнения", "Укажите адрес"):  # the old and the new build
            nodes = tree(title)
            self.assertIs(capture_script["address_field"](nodes), nodes[2])
        self.assertIsNone(capture_script["address_field"](tree("Укажите адрес")[:1]))

    def test_the_welcome_title_is_found_when_it_wraps(self):
        shown = capture_script["welcome_shown"]
        for text in ("Все услуги для вашего дома", "Заказывайте&#10;в несколько касаний", "Book in a few taps"):
            self.assertTrue(shown(ElementTree.fromstring(f'<h><node content-desc="{text}"/></h>').findall("node")))
        self.assertFalse(shown(ElementTree.fromstring('<h><node text="Главная"/></h>').findall("node")))

    def test_no_lookup_is_chained_with_or(self):
        source = (Path(__file__).parent / "dev-login-capture.py").read_text(encoding="utf-8")
        self.assertEqual([], re.findall(r"(?:containing|labelled|tightest)\(tree[^\n]*?\) or (?:containing|labelled|tightest)\(", source))

    def test_any_node_contains_matches_text_and_content_desc(self):
        tree = ElementTree.fromstring(
            """<hierarchy>
              <node text="Учебный проезд, 12 (тестовый адрес), 21"/>
              <node content-desc="Адрес на карте"/>
            </hierarchy>"""
        )
        contains = capture_script["_any_node_contains"]
        self.assertIs(contains(list(tree), "(тестовый адрес)"), tree[0])
        self.assertIs(contains(list(tree), "Адрес на карте"), tree[1])
        self.assertIsNone(contains(list(tree), "нет такой строки"))

    def test_any_node_contains_prefers_the_smallest_matching_node(self):
        tree = ElementTree.fromstring(
            """<hierarchy>
              <node text="Карточка целиком (тестовый адрес)" bounds="[0,0][900,1200]"/>
              <node text="Учебный проезд, 12 (тестовый адрес), 21" bounds="[180,600][900,660]"/>
            </hierarchy>"""
        )
        contains = capture_script["_any_node_contains"]
        self.assertIs(contains(list(tree), "(тестовый адрес)"), tree[1])

    def test_bounds_point_interpolates_within_bounds(self):
        point = capture_script["_bounds_point"]
        self.assertEqual(point("[100,200][300,400]", 0.5, 0.5), (200, 300))
        self.assertEqual(point("[100,200][300,400]", 0.15, 0.85), (130, 370))
        self.assertEqual(point("[0,0][10,10]", 0.85, 0.5), (8, 5))


class FailureDiagnosticsTest(unittest.TestCase):
    def test_logcat_keeps_app_and_flutter_lines_and_redacts_digits_and_code_values(self):
        raw = "\n".join([
            "12-23 10:00:01.123  4321  4321 I flutter : zangar-signin request failed: network (status 502 invalid_request)",
            "12-23 10:00:02.000  4321  4400 D OkHttp  : sent code=123456 to +77019990003",
            '12-23 10:00:03.000  999   999 I SurfaceFlinger: unrelated 123456',
            "12-23 10:00:04.000  4321  4321 W kz.zangar.zangar_pro: otp: 654321 txn=ABCDEF",
        ])
        kept = filter_logcat(raw, "kz.zangar.zangar_pro")
        self.assertEqual(len(kept), 3)
        text = "\n".join(kept)
        self.assertIn("status 502 invalid_request", text)
        self.assertNotRegex(text, r"\d{4,}")
        self.assertNotIn("ABCDEF", text)
        self.assertNotIn("SurfaceFlinger", text)

    def test_capture_failing_before_the_code_writes_a_redacted_diagnostics_file(self):
        import tempfile

        logcat = b"12-23 10:00:01.123  4321  4321 I flutter : failed code=123456\n"

        def fake_adb(*args, **kwargs):
            return logcat if args[:1] == ("logcat",) and "-d" in args else b""

        def fake_wait(*args, **kwargs):
            raise RuntimeError("Timed out waiting for phone form 123456")

        with tempfile.TemporaryDirectory() as tmp:
            old = os.getcwd()
            os.chdir(tmp)
            try:
                with patch.dict(os.environ, {"DEV_TEST_LOGIN_CODE": "123456"}), patch.dict(
                    capture.__globals__, {"adb": fake_adb, "wait_for": fake_wait}
                ):
                    with self.assertRaises(RuntimeError):
                        capture("pro", Path("x.apk"), Path("out.png"))
                body = Path("dev-login-diagnostics/pro-failure.txt").read_text()
            finally:
                os.chdir(old)
        self.assertIn("Timed out waiting for phone form", body)
        self.assertIn("flutter", body)
        self.assertNotIn("123456", body)


class ProSubScreenCaptureTest(unittest.TestCase):
    TABS = '<node text="Сегодня"/>'

    def run_capture(self, name, screens):
        """Drive an optional capture over a fake device: each tap/Back moves to the next fake tree."""
        function = capture_script[name]
        trees = [list(ElementTree.fromstring(f"<h>{body}</h>")) for body in screens]
        state = {"at": 0}
        taps, shots, keys = [], [], []

        def forward(*args, **kwargs):
            state["at"] = min(state["at"] + 1, len(trees) - 1)

        def fake_tap(node):
            taps.append(node.get("content-desc") or node.get("text"))
            forward()

        def fake_adb(*args, **kwargs):
            if "keyevent" in args:
                keys.append(args[-1])
                forward()

        def fake_wait(package, match, description, seconds=100):
            value = match(trees[state["at"]])
            if value is None:
                raise RuntimeError(f"Timed out waiting for {description}")
            return value

        fakes = {
            "nodes": lambda _: trees[state["at"]],
            "tap": fake_tap,
            "adb": fake_adb,
            "wait_for": fake_wait,
            "capture_png": shots.append,
        }
        with patch.dict(function.__globals__, fakes), patch("time.sleep"), patch("builtins.print"):
            function("pro", lambda screen, dark: screen, False)
        return taps, shots, keys

    def test_job_capture_opens_only_the_order_card_and_returns(self):
        card = '<node content-desc="№ Z-1&#10;Замена розетки · DEV"/>' + self.TABS
        details = '<node text="Детали нового заказа"/><node text="Принять заказ"/><node text="Отказаться"/>'
        taps, shots, keys = self.run_capture("capture_pro_job", [card, details, card])
        self.assertEqual(taps, ["№ Z-1\nЗамена розетки · DEV"])
        self.assertEqual(shots, ["job", "job-bottom"])
        self.assertEqual(keys, ["KEYCODE_BACK"])

    def test_job_capture_without_an_order_is_skipped_without_leaving_the_app(self):
        taps, shots, keys = self.run_capture("capture_pro_job", [self.TABS])
        self.assertEqual((taps, shots, keys), ([], [], []))

    def test_job_capture_failure_on_a_pushed_screen_goes_back(self):
        card = '<node text="Замена розетки · DEV"/>' + self.TABS
        _, shots, keys = self.run_capture("capture_pro_job", [card, '<node text="?"/>', card])
        self.assertEqual(shots, [])
        self.assertEqual(keys, ["KEYCODE_BACK"])

    def test_reviews_capture_waits_for_loaded_content_and_returns(self):
        profile = '<node text="Мои данные"/><node text="Отзывы и рейтинг"/>' + self.TABS
        # The rating header is one semantics label; the empty list shows its title.
        for body in ('<node content-desc="Оценка 4,8 из 5"/>', '<node content-desc="Отзывов пока нет"/>'):
            with self.subTest(body=body):
                reviews = '<node text="Отзывы"/>' + body
                taps, shots, keys = self.run_capture("capture_pro_reviews", [profile, reviews, profile])
                self.assertEqual(taps, ["Отзывы и рейтинг"])
                self.assertEqual(shots, ["reviews"])
                self.assertEqual(keys, ["KEYCODE_BACK"])

    def test_days_off_capture_opens_the_schedule_row_and_returns(self):
        schedule = '<node text="Неделя"/><node content-desc="Выходные дни&#10;Отпуск, праздник, больничный"/>' + self.TABS
        opened = '<node text="Выходные дни"/><node text="Добавить выходные"/>'
        taps, shots, keys = self.run_capture("capture_pro_time_off", [schedule, opened, schedule])
        self.assertEqual(taps, ["Выходные дни\nОтпуск, праздник, больничный"])
        self.assertEqual(shots, ["time-off"])
        self.assertEqual(keys, ["KEYCODE_BACK"])


class BusinessFlowOrderTest(unittest.TestCase):
    def test_today_summary_runs_after_every_other_capture(self):
        """Opening it has killed the CI emulator (QA-0026): anything after it would be lost."""
        flow = inspect.getsource(capture_script["_business_flow"])
        tail = flow[flow.index('capture_png(screen("today-summary"))'):]
        self.assertEqual(1, tail.count("capture_png("), "only the summary itself is captured from here on")


class HomeScrollTest(unittest.TestCase):
    def test_home_is_captured_until_a_swipe_no_longer_moves_it(self):
        scroll = capture_script["scroll_home"]
        screens = [[{"text": name}] for name in ("top", "middle", "end", "end")]
        shots = []
        with patch.dict(scroll.__globals__, {"nodes": lambda _p: screens.pop(0), "adb": lambda *_a: None}), patch("time.sleep"):
            scroll("pkg", shots.append, "home")
        self.assertEqual(["home-2", "home-3"], shots)


class AdbRetryTest(unittest.TestCase):
    adb = staticmethod(capture_script["adb"])

    @staticmethod
    def proc(code, err=b""):
        class P:
            returncode = code
            stderr = err
            stdout = b"out"
        return P()

    def test_idempotent_read_retries_transport_error_only(self):
        seq = [self.proc(1, b"error: closed"), self.proc(0)]
        with patch("time.sleep"), patch("subprocess.run", side_effect=seq) as run:
            self.assertEqual(b"out", self.adb("shell", "rm", "-f", "/x"))
        self.assertEqual(2, run.call_count)

    def test_tap_is_never_retried(self):
        with patch("time.sleep"), patch("subprocess.run", return_value=self.proc(1, b"error: closed")) as run:
            with self.assertRaises(RuntimeError):
                self.adb("shell", "input", "tap", "1", "2")
        self.assertEqual(1, run.call_count)

    def test_payload_command_is_never_retried(self):
        with patch("time.sleep"), patch("subprocess.run", return_value=self.proc(1, b"error: closed")) as run:
            with self.assertRaises(RuntimeError):
                self.adb("shell", "sh", "-s", payload=b"input text 123456\n")
        self.assertEqual(1, run.call_count)

    def test_functional_error_is_not_retried_and_payload_not_in_message(self):
        with patch("time.sleep"), patch("subprocess.run", return_value=self.proc(1, b"No such file")) as run:
            with self.assertRaises(RuntimeError) as ctx:
                self.adb("shell", "rm", "-f", "/x")
        self.assertEqual(1, run.call_count)
        self.assertNotIn("123456", str(ctx.exception))

    def test_attempts_are_bounded(self):
        with patch("time.sleep"), patch("subprocess.run", return_value=self.proc(1, b"error: closed")) as run:
            with self.assertRaises(RuntimeError):
                self.adb("exec-out", "cat", "/x")
        self.assertEqual(3, run.call_count)


if __name__ == "__main__":
    unittest.main()
