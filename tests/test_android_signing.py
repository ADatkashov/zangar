"""Android release signing: the debug key may sign only a DEV APK, and no signing material enters the repository.

Two layers. Static checks over the app build files and workflows, and behaviour checks that run the shared Gradle
script against a stand-in `android` block (no Android SDK, no plugins, no network). The real APK build is verified by
the app workflows."""
import base64
import os
import pathlib
import re
import shutil
import subprocess
import tempfile
import unittest

import yaml

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHARED = ROOT / "scripts/android/release-signing.gradle"
APPS = ("client", "business", "pro", "control")
WORKFLOWS = ROOT / ".github/workflows"
RELEASE = WORKFLOWS / "android-release.yml"


class AndroidSigningConfigurationTest(unittest.TestCase):
    def test_every_app_takes_its_release_signing_from_the_shared_script_only(self):
        projects = sorted(p.parent.name for p in ROOT.glob("apps/*/android"))
        self.assertEqual(sorted(f"zangar_{app}" for app in APPS), projects)
        for app in projects:
            android = ROOT / "apps" / app / "android"
            build = (android / "app/build.gradle.kts").read_text()
            self.assertIn('apply(from = rootDir.resolve("../../../scripts/android/release-signing.gradle"))', build, app)
            for path in [*android.rglob("*.gradle"), *android.rglob("*.gradle.kts")]:
                code = re.sub(r"//.*", "", path.read_text())
                self.assertNotRegex(code, r"signingConfig|signingConfigs|initWith", f"{path}: signing belongs to {SHARED.name}")

    def test_the_shared_script_reaches_the_debug_key_only_through_the_dev_condition(self):
        code = re.sub(r"//.*", "", SHARED.read_text())
        self.assertEqual(1, code.count("signingConfigs.debug"))
        self.assertIn("devBuild && !configured ? signingConfigs.debug : null", code)
        self.assertIn("def devBuild = zangarEnv == 'DEV'", code)

    def test_no_signing_material_is_tracked_and_it_is_ignored(self):
        tracked = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, check=True).stdout.split()
        self.assertEqual([], [f for f in tracked if re.search(r"\.(jks|keystore|p12)$|(^|/)key\.properties$", f)])
        for path in ("upload.jks", "apps/zangar_client/android/key.properties", "release.keystore", "docs/key.p12"):
            self.assertEqual(0, subprocess.run(["git", "check-ignore", "-q", path], cwd=ROOT).returncode, path)

    def test_every_flutter_android_build_is_dev_except_the_release_workflow(self):
        for path in WORKFLOWS.glob("*.yml"):
            for line in path.read_text().splitlines():
                if not re.search(r"flutter build (apk|appbundle|aab)\b", line):
                    continue
                if path == RELEASE:
                    self.assertIn("flutter build appbundle", line)
                    self.assertIn("--dart-define=ZANGAR_ENV=PROD", line)
                else:
                    self.assertIn("flutter build apk", line, f"{path.name}: store builds belong to {RELEASE.name}")
                    self.assertEqual(["DEV"], re.findall(r"ZANGAR_ENV=(\w+)", line), path.name)

    def test_app_workflows_prove_the_refusal_and_watch_the_shared_script(self):
        for app in APPS:
            text = (WORKFLOWS / f"{app}-app.yml").read_text()
            self.assertIn("./gradlew :app:verifyReleaseSigning", text, app)
            self.assertEqual(2, text.count("- 'scripts/android/**'"), app)

    def test_release_workflow_is_manual_protected_and_publishes_nothing(self):
        text = RELEASE.read_text()
        workflow = yaml.safe_load(text)
        self.assertEqual({"workflow_dispatch"}, set(workflow.get(True, workflow.get("on"))))
        for path in WORKFLOWS.glob("*.yml"):
            jobs = yaml.safe_load(path.read_text())["jobs"]
            for name, job in jobs.items():
                if re.search(r"secrets\.(ZANGAR_)?ANDROID_", yaml.safe_dump(job)):
                    self.assertEqual((RELEASE.name, "android-release"), (path.name, job.get("environment")), name)
        steps = workflow["jobs"]["build"]["steps"]
        cleanup = next(step for step in steps if step.get("name") == "Remove the keystore")
        self.assertEqual("always()", cleanup["if"])
        for step in steps:
            if "upload-artifact" in step.get("uses", ""):
                self.assertLess(steps.index(cleanup), steps.index(step))
                for line in step["with"]["path"].splitlines():
                    self.assertRegex(line, r"app-release\.aab(\.sha256)?$")
        self.assertNotRegex(text, r"(?i)upload-google-play|androidpublisher|fastlane|supply\b|gradle-play-publisher")


# The stand-in for the parts of the Android Gradle plugin the script touches.
STUB = """
class Signing {
    final String name
    File storeFile
    String storePassword, keyAlias, keyPassword
    Signing(String name) { this.name = name }
}
class BuildType {
    final String name
    Signing signingConfig
    BuildType(String name) { this.name = name }
}
class Android {
    def signingConfigs
    def buildTypes
    def signingConfigs(Closure c) { signingConfigs.configure(c) }
    def buildTypes(Closure c) { buildTypes.configure(c) }
}
def android = extensions.create('android', Android)
android.signingConfigs = objects.domainObjectContainer(Signing)
android.buildTypes = objects.domainObjectContainer(BuildType)
android.signingConfigs.create('debug')
android.buildTypes.create('release')
apply from: '%s'
['preDebugBuild', 'preReleaseBuild', 'bundleRelease', 'packageReleaseBundle'].each { tasks.register(it) }
tasks.register('report') {
    def release = android.buildTypes.release
    doLast { println "signed-by=${release.signingConfig?.name}" }
}
"""


class AndroidSigningBehaviourTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.gradle = shutil.which("gradle")
        if not cls.gradle or not shutil.which("keytool"):
            if os.environ.get("CI"):
                raise AssertionError("gradle and keytool are required in CI")
            raise unittest.SkipTest("gradle and keytool are not installed")
        cls.temp = tempfile.TemporaryDirectory()
        cls.project = pathlib.Path(cls.temp.name)
        (cls.project / "settings.gradle").write_text("rootProject.name = 'signing'\n")
        (cls.project / "build.gradle").write_text(STUB % SHARED)
        # Throwaway keys generated for this run; they never leave the temporary directory.
        cls.password = base64.urlsafe_b64encode(os.urandom(12)).decode()
        cls.keystore = cls._keystore("upload.p12", "CN=Signing test")
        cls.debug_certificate = cls._keystore("debug.p12", "CN=Android Debug,O=Android,C=US")

    @classmethod
    def _keystore(cls, name, subject):
        path = cls.project / name
        subprocess.run(["keytool", "-genkeypair", "-keystore", str(path), "-storetype", "PKCS12", "-storepass",
                        cls.password, "-alias", "upload", "-keyalg", "RSA", "-keysize", "2048", "-validity", "2",
                        "-dname", subject], check=True, capture_output=True)
        return path

    @classmethod
    def tearDownClass(cls):
        subprocess.run([cls.gradle, "--stop"], cwd=cls.project, capture_output=True)
        cls.temp.cleanup()

    def run_gradle(self, *tasks, defines=None, key=None, extra=None):
        env = {k: v for k, v in os.environ.items() if not k.startswith("ZANGAR_ANDROID_")}
        if key:
            env.update(ZANGAR_ANDROID_KEYSTORE_PATH=str(key), ZANGAR_ANDROID_KEYSTORE_PASSWORD=self.password,
                       ZANGAR_ANDROID_KEY_ALIAS="upload")
        env.update(extra or {})
        command = [self.gradle, "--offline", "--console=plain", "--daemon", *tasks]
        if defines:
            encoded = ",".join(base64.b64encode(d.encode()).decode() for d in defines)
            command.append(f"-Pdart-defines={encoded}")
        result = subprocess.run(command, cwd=self.project, env=env, capture_output=True, text=True, timeout=600)
        output = result.stdout + result.stderr
        self.assertNotIn(self.password, output)
        return result.returncode, output

    def assert_refused(self, message, *tasks, **kwargs):
        code, output = self.run_gradle(*tasks, **kwargs)
        self.assertNotEqual(0, code, output)
        self.assertIn(message, output)

    def assert_signed_by(self, name, *tasks, **kwargs):
        code, output = self.run_gradle("report", *tasks, **kwargs)
        self.assertEqual(0, code, output)
        self.assertIn(f"signed-by={name}", output)

    def test_dev_apk_without_a_keystore_is_debug_signed(self):
        self.assert_signed_by("debug", "preReleaseBuild", defines=["ZANGAR_ENV=DEV"])

    def test_release_without_a_keystore_fails_unless_it_is_explicitly_dev(self):
        for defines in (None, ["ZANGAR_ENV=PROD"], ["ZANGAR_ENV=dev"], ["ZANGAR_ENV=DEV", "ZANGAR_ENV=PROD"]):
            with self.subTest(defines=defines):
                self.assert_refused("release signing is not configured", "preReleaseBuild", defines=defines)
        self.assert_signed_by("null", defines=["ZANGAR_ENV=PROD"])

    def test_debug_builds_need_nothing(self):
        code, output = self.run_gradle("preDebugBuild")
        self.assertEqual(0, code, output)

    def test_an_app_bundle_needs_the_keystore_even_for_dev(self):
        for task in ("bundleRelease", "packageReleaseBundle"):
            with self.subTest(task=task):
                self.assert_refused("needs the release keystore", task, defines=["ZANGAR_ENV=DEV"])

    def test_the_owner_keystore_signs_a_production_bundle(self):
        self.assert_signed_by("zangarRelease", "preReleaseBuild", "bundleRelease", defines=["ZANGAR_ENV=PROD"],
                              key=self.keystore)

    def test_key_properties_is_accepted(self):
        properties = self.project / "key.properties"
        properties.write_text(f"storeFile=upload.p12\nstorePassword={self.password}\nkeyAlias=upload\n")
        try:
            self.assert_signed_by("zangarRelease", "bundleRelease")
        finally:
            properties.unlink()

    def test_broken_configuration_fails_and_never_falls_back_to_the_debug_key(self):
        cases = {
            "not found": {"key": self.project / "absent.p12"},
            "incomplete, missing: storePassword": {"extra": {"ZANGAR_ANDROID_KEYSTORE_PATH": str(self.keystore),
                                                             "ZANGAR_ANDROID_KEY_ALIAS": "upload"}},
            "password was incorrect": {"key": self.keystore,
                                       "extra": {"ZANGAR_ANDROID_KEYSTORE_PASSWORD": "not-the-password"}},
            "no private key": {"key": self.keystore, "extra": {"ZANGAR_ANDROID_KEY_ALIAS": "other"}},
            "debug certificate": {"key": self.debug_certificate},
        }
        for message, kwargs in cases.items():
            with self.subTest(message=message):
                self.assert_refused(message, "preReleaseBuild", defines=["ZANGAR_ENV=DEV"], **kwargs)


if __name__ == "__main__":
    unittest.main()
