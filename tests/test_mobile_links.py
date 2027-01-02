import json
import plistlib
import shutil
import tempfile
import unittest
from pathlib import Path
from xml.etree import ElementTree

from scripts.mobile_links import ROLES, prepare

ROOT = Path(__file__).resolve().parents[1]
NS = "{http://schemas.android.com/apk/res/android}"


class MobileLinks(unittest.TestCase):
    def test_each_role_uses_only_its_own_domain_and_paths(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for role in ROLES:
                app = Path("apps") / f"zangar_{role}"
                for part in ("android/app/build.gradle.kts", "android/app/src/main/AndroidManifest.xml",
                             "ios/Runner/Runner.entitlements", "lib/verified_link_host.dart"):
                    dest = root / app / part
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(ROOT / app / part, dest)
                host = role + ".example.test"
                package = "kz.zangar.zangar_" + role
                args = [package, ":".join(["AB"] * 32), "A123456789", "test.example." + role]
                for bad in ("", "other.test/path", "https://wrong.test", "*.example.test"):
                    with self.assertRaises(ValueError):
                        prepare(root, root, role, bad, *args)
                prepare(root, root, role, host, *args)
                files = root / host / ".well-known"
                data = json.loads((files / "assetlinks.json").read_text())
                self.assertEqual(data[0]["target"]["package_name"], package)
                apple = json.loads((files / "apple-app-site-association").read_text())
                paths = apple["applinks"]["details"][0]["paths"]
                self.assertTrue(all(p.startswith("/" + role + "/") for p in paths))
                info = plistlib.loads((root / app / "ios/Runner/Runner.entitlements").read_bytes())
                self.assertEqual(info["com.apple.developer.associated-domains"], ["applinks:" + host])
                self.assertIn("aps-environment", info)
                manifest = ElementTree.parse(root / app / "android/app/src/main/AndroidManifest.xml")
                targets = [d for d in manifest.findall("./application/activity/intent-filter/data")
                           if d.get(NS + "scheme") == "https"]
                self.assertEqual(len(targets), len(paths))
                self.assertEqual({d.get(NS + "host") for d in targets}, {host})
                self.assertIn(host, (root / app / "lib/verified_link_host.dart").read_text())
                with self.assertRaises(ValueError):
                    prepare(root, root, role, host, *args)

    def test_the_deep_link_host_is_added_to_the_client_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            app = Path("apps/zangar_client")
            for part in ("android/app/build.gradle.kts", "android/app/src/main/AndroidManifest.xml",
                         "ios/Runner/Runner.entitlements", "lib/verified_link_host.dart"):
                (root / app / part).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / app / part, root / app / part)
            args = ["client.example.test", "kz.zangar.zangar_client", ":".join(["AB"] * 32), "A123456789", "test.example.client"]
            with self.assertRaises(ValueError):
                prepare(root, root, "business", *args, link_host="go.example.test")
            with self.assertRaises(ValueError):
                prepare(root, root, "client", *args, link_host="https://go.example.test")
            prepare(root, root, "client", *args, link_host="go.example.test")
            info = plistlib.loads((root / app / "ios/Runner/Runner.entitlements").read_bytes())
            self.assertEqual(info["com.apple.developer.associated-domains"],
                             ["applinks:client.example.test", "applinks:go.example.test"])
            manifest = ElementTree.parse(root / app / "android/app/src/main/AndroidManifest.xml")
            links = [d for d in manifest.findall("./application/activity/intent-filter/data")
                     if d.get(NS + "host") == "go.example.test"]
            self.assertEqual([d.get(NS + "pathPrefix") for d in links], ["/l/"])
            self.assertIn("deepLinkHost = 'go.example.test';", (root / app / "lib/verified_link_host.dart").read_text())

    def test_launcher_target_and_localization(self):
        for role in ("client", "business", "pro"):
            app = ROOT / "apps" / f"zangar_{role}"
            res = app / "android/app/src/main/res"
            action = ElementTree.parse(res / "xml/zangar_shortcuts.xml").find("./shortcut/intent")
            self.assertIsNone(action.get(NS + "data"))
            self.assertEqual(action.get(NS + "action"), f"kz.zangar.zangar_{role}.OPEN_INBOX")
            activity = next((app / "android/app/src/main/kotlin").rglob("MainActivity.kt"))
            self.assertIn(f'InboxActivity("/{role}/inbox")', activity.read_text())
            self.assertEqual(action.get(NS + "targetClass"), f"kz.zangar.zangar_{role}.MainActivity")
            runner = app / "ios/Runner"
            info = plistlib.loads((runner / "Info.plist").read_bytes())
            item = info["UIApplicationShortcutItems"][0]
            self.assertEqual(item["UIApplicationShortcutItemType"], "zangar.inbox")
            for lang in ("en", "ru", "kk"):
                folder = "values" if lang == "en" else "values-" + lang
                label = ElementTree.parse(res / folder / "zangar_shortcut.xml").find("./string").text
                key = item["UIApplicationShortcutItemTitle"]
                self.assertIn(f'"{key}" = "{label}";', (runner / f"{lang}.lproj/InfoPlist.strings").read_text())
