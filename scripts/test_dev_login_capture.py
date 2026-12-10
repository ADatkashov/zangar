import os
import runpy
import unittest
from pathlib import Path
from unittest.mock import patch
from xml.etree import ElementTree

capture_script = runpy.run_path(str(Path(__file__).with_name("dev-login-capture.py")))
capture = capture_script["capture"]
signed_in = capture_script["signed_in"]


class DeviceCaptureTest(unittest.TestCase):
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


if __name__ == "__main__":
    unittest.main()
