"""Source configuration checks. Device behavior requires separate acceptance."""
import plistlib
import re
import unittest
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
APPS = [ROOT / "apps" / f"zangar_{role}" for role in ("client", "business", "pro", "control")]
ANDROID = "{http://schemas.android.com/apk/res/android}"


class DeviceCapabilities(unittest.TestCase):
    def test_navigator_visibility(self):
        common = {"dgis", "yandexmaps", "yandexnavi"}
        for app in APPS:
            with self.subTest(app=app.name):
                manifest = ElementTree.parse(app / "android/app/src/main/AndroidManifest.xml")
                schemes = {node.get(ANDROID + "scheme") for node in manifest.findall("./queries/intent/data")}
                self.assertFalse((common | {"google.navigation"}) - schemes)
                info = plistlib.loads((app / "ios/Runner/Info.plist").read_bytes())
                ios = info["LSApplicationQueriesSchemes"]
                self.assertFalse((common | {"comgooglemaps", "maps"}) - set(ios))
                self.assertEqual(len(ios), len(set(ios)))

    def test_picker_does_not_request_full_metadata(self):
        for app in APPS:
            with self.subTest(app=app.name):
                calls = 0
                for path in (app / "lib").rglob("*.dart"):
                    for args in re.findall(r"\.pick(?:Multi)?Image\s*\(([^;]*)\)\s*;", path.read_text()):
                        calls += 1
                        self.assertRegex(args, r"\brequestFullMetadata:\s*false\b", str(path))
                self.assertGreater(calls, 0)

    def test_android_permissions(self):
        for app in APPS:
            with self.subTest(app=app.name):
                manifest = ElementTree.parse(app / "android/app/src/main/AndroidManifest.xml")
                permissions = {p.get(ANDROID + "name") for p in manifest.findall("./uses-permission")}
                expected = {"INTERNET", "POST_NOTIFICATIONS"}
                if app.name in {"zangar_client", "zangar_pro"}:
                    expected.update({"ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION"})
                self.assertEqual(permissions, {"android.permission." + name for name in expected})

    def test_localized_photo_purpose(self):
        for app in APPS:
            runner = app / "ios/Runner"
            key = "NSPhotoLibraryUsageDescription"
            fallback = plistlib.loads((runner / "Info.plist").read_bytes())[key]
            for language in ("ru", "kk", "en"):
                with self.subTest(app=app.name, language=language):
                    strings = (runner / f"{language}.lproj/InfoPlist.strings").read_text()
                    values = re.findall(rf'^"{key}" = "([^"]+)";$', strings, re.MULTILINE)
                    self.assertEqual(len(values), 1)
                    if language == "ru":
                        self.assertEqual(values[0], fallback)
