import unittest

from scripts.hardcode_quality import analyse

APP = 'apps/zangar_client/lib/x.dart'
SERVICE = 'services/home-services/src/main/java/com/zangar/homeservices/x/X.java'


class HardcodeQualityTest(unittest.TestCase):
    def rules(self, path, source):
        return [finding.split('[')[1].split(']')[0] for finding in analyse({path: source})]

    def test_app_code_rejects_urls_hosts_phones_and_cities(self):
        self.assertEqual(['dart-url'], self.rules(APP, "final u = 'https://api.example.kz/v1';"))
        self.assertEqual(['dart-address'], self.rules(APP, "final h = '10.0.2.2';"))
        self.assertEqual(['phone-number'], self.rules(APP, "final p = '+77010000000';"))
        self.assertEqual(['dart-city'], self.rules(APP, "final c = 'astana';"))

    def test_config_comments_tests_and_markers_are_allowed(self):
        self.assertEqual([], self.rules('apps/zangar_client/lib/config.dart', "const u = 'https://api.example.kz';"))
        self.assertEqual([], self.rules(APP, "/// e.g. 'https://api.example.kz'"))
        self.assertEqual([], self.rules('apps/zangar_client/test/x_test.dart', "const p = '+77010000000';"))
        self.assertEqual([], self.rules(APP, "const c = 'astana'; // hardcode-ok: icon key"))
        self.assertEqual(['dart-city'], self.rules(APP, "const c = 'astana'; // hardcode-ok:"))

    def test_secret_literals_are_rejected_without_echoing_them(self):
        value = 'not-a-real-value-123'
        finding = analyse({SERVICE: f'String clientSecret = "{value}";'})
        self.assertEqual(1, len(finding))
        self.assertNotIn(value, finding[0])
        self.assertEqual([], self.rules(SERVICE, 'String password = "${DB_PASSWORD}";'))
        url = 'postgres://' + 'app:not-real-123@db.example.kz/app'
        self.assertEqual(['credentials-in-url'], self.rules('infrastructure/x.tf', f'url = "{url}"'))

    def test_backend_single_sources(self):
        self.assertEqual(['java-time-zone'], self.rules(SERVICE, 'ZoneId.of("Asia/Almaty")'))
        self.assertEqual([], self.rules('services/home-services/src/main/java/com/zangar/homeservices/shared/WireTime.java',
                                        'ZoneId.of("Asia/Almaty")'))
        self.assertEqual(['java-default-city'], self.rules(SERVICE, 'city = "almaty";'))
        self.assertEqual(['java-operator-role'], self.rules(SERVICE, '"super_admin".equals(role)'))


if __name__ == '__main__':
    unittest.main()
