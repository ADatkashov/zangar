import unittest

from scripts.architecture_quality import regressions, violations


class QualityTest(unittest.TestCase):
    def test_size_ratchets_down(self):
        def result(n):
            return violations({'services/a/SomeController.java': 'x\n' * n})
        self.assertFalse(result(300))
        self.assertTrue(regressions({}, result(301)))
        self.assertFalse(regressions(result(310), result(305)))
        self.assertTrue(regressions(result(305), result(306)))

    def test_dart_relative_and_package_cycle(self):
        files = {'apps/a/lib/main.dart': "import 'src/b.dart';",
                 'apps/a/lib/src/b.dart': "export 'package:a/main.dart';"}
        self.assertEqual(len(violations(files)), 2)
        files['apps/a/lib/main.dart'] = ''
        self.assertFalse(violations(files))

    def test_app_boundaries(self):
        files = {'apps/a/lib/main.dart': "import 'package:b/main.dart';",
                 'apps/b/lib/main.dart': '',
                 'packages/common/lib/view.dart': "import '../../../apps/a/lib/main.dart';"}
        self.assertEqual(len(violations(files)), 2)

    def test_service_imports(self):
        files = {'services/a/A.java': 'package a;\nimport static b.B.value;',
                 'services/b/B.java': 'package b;\nimport a.*;'}
        self.assertEqual(len(violations(files)), 4)

    def test_migrations_are_scoped_and_normalized(self):
        files = {'services/a/db/migration/V1__first.sql': '',
                 'services/b/db/migration/V1__other.sql': ''}
        self.assertFalse(violations(files))
        files['services/a/db/migration/archive/V01_0__duplicate.sql'] = ''
        with self.assertRaisesRegex(ValueError, 'Duplicate Flyway'):
            violations(files)

    def test_conditional_dart_and_part_boundaries(self):
        files = {
            'apps/a/lib/main.dart': (
                "export 'default.dart'\n if (dart.library.io) 'package:b/native.dart'\n"
                " if (dart.library.js_interop) 'package:b/web.dart';\n"
                "part '../../b/lib/part.dart';"
            ),
            'apps/b/lib/native.dart': '',
            'apps/b/lib/web.dart': '',
            'apps/b/lib/part.dart': "part of 'web.dart';",
        }
        self.assertEqual(len(violations(files)), 3)

    def test_platform_and_template_are_not_service_libraries(self):
        files = {
            'platform/identity/sms-otp/src/Grant.java': 'package identity;',
            'templates/spring-service/src/Example.java': 'package example;',
            'services/a/A.java': 'import identity.Grant;\nimport example.Example;',
        }
        self.assertEqual(len(violations(files)), 2)
