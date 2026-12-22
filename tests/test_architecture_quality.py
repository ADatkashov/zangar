import unittest

from scripts.architecture_quality import changed_migrations, regressions, violations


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

    def test_long_chain_and_cycle_do_not_depend_on_recursion_limit(self):
        files = {f'm{i}.dart': f"import 'm{i + 1}.dart';" for i in range(1500)}
        self.assertFalse(violations(files))
        files['m1500.dart'] = "export 'm0.dart';"
        self.assertEqual(len(violations(files)), 1501)

    def test_only_edges_within_cycles_are_reported(self):
        files = {
            'a.dart': "import 'b.dart';",
            'b.dart': "export 'a.dart';\nimport 'c.dart';",
            'c.dart': "import 'd.dart';",
            'd.dart': "import 'c.dart';\nimport 'dart:async';",
            'e.dart': "import 'b.dart';\nimport 'd.dart';",
        }
        expected = {('cycle', f'{a}.dart', f'{b}.dart')
                    for a, b in ('ab', 'ba', 'cd', 'dc')}
        self.assertEqual(set(violations(files)), expected)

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

    def test_versioned_migration_history_is_append_only(self):
        root = 'services/a/src/main/resources/db/migration/'
        path = root + 'V1_2__create.sql'
        base = {path: 'SELECT 1;'}
        for head in ({}, {path: 'SELECT 2;'}, {root + 'V1_2__rename.sql': base[path]}):
            with self.subTest(head=head):
                self.assertEqual(changed_migrations(base, head), [path])
        self.assertFalse(changed_migrations(base, {**base, root + 'V2__add.sql': 'SELECT 2;'}))

    def test_repeatables_templates_and_fixtures_have_no_immutable_history(self):
        base = {'services/a/src/main/resources/db/migration/R__view.sql': 'old',
                'services/a/src/test/resources/db/migration/V1__seed.sql': 'old',
                'templates/spring-service/src/main/resources/db/migration/V1__sample.sql': 'old'}
        self.assertFalse(changed_migrations(base, {}))
