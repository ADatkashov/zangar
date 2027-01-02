import json
import tempfile
import unittest
from pathlib import Path

from scripts.quality import screens

APP = 'apps/zangar_client'


def write(root, path, text):
    target = root / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding='utf-8')


def record(identifier, *flutter):
    return {'id': identifier, 'app': 'client', 'title': identifier, 'status': 'FLUTTER_IMPLEMENTED',
            'flutter': list(flutter)}


class ScreenCoverageTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        write(self.root, f'{APP}/lib/a.dart', 'class HomeScreen extends StatelessWidget {}\n')
        write(self.root, f'{APP}/lib/b.dart', 'class CartScreen extends StatefulWidget {}\n')
        write(self.root, f'{APP}/lib/c.dart', 'class LostScreen extends StatelessWidget {}\n')
        write(self.root, f'{APP}/lib/d.dart', 'class ExtraPage extends StatelessWidget {}\n')
        write(self.root, screens.REGISTRY, json.dumps({'screens': [
            record('CL-HS-001', f'{APP}/lib/a.dart'), record('CL-HS-002', f'{APP}/lib/b.dart'),
            record('CL-HS-003', f'{APP}/lib/c.dart'), record('CL-HS-004', f'{APP}/lib/gone.dart')]}))
        write(self.root, f'{APP}/test/a_test.dart', "import 'package:zangar_client/a.dart';\nLocale('kk');\n")
        write(self.root, f'{APP}/test/b_test.dart', 'await pump(const CartScreen(), theme: ThemeMode.dark);\n')
        # The same widget name in another app must not link to the client screen.
        write(self.root, 'apps/zangar_pro/test/c_test.dart', 'await pump(const LostScreen());\n')

    def rows(self, **kwargs):
        data = screens.matrix(self.root, **kwargs)
        return data, {row['id']: row for row in data['screens']}

    def test_links_by_import_or_widget_name_within_the_same_app(self):
        data, rows = self.rows()
        self.assertEqual([f'{APP}/test/a_test.dart'], rows['CL-HS-001']['tests'])
        self.assertEqual(['kk'], rows['CL-HS-001']['signals'])
        self.assertEqual(['dark'], rows['CL-HS-002']['signals'])
        self.assertEqual([], rows['CL-HS-003']['tests'])
        self.assertEqual([f'{APP}/lib/gone.dart'], rows['CL-HS-004']['missingSources'])
        self.assertEqual(['ExtraPage'], [item['widget'] for item in data['unregistered']])

    def test_executed_share_comes_from_lcov_and_is_absent_without_it(self):
        self.assertIsNone(self.rows()[1]['CL-HS-001']['executed'])
        write(self.root, 'evidence/app-client--a1/lcov.info',
              'SF:lib/a.dart\nDA:1,3\nDA:2,0\nend_of_record\nSF:lib/b.dart\nDA:1,0\nend_of_record\n')
        data, rows = self.rows(evidence=self.root / 'evidence')
        self.assertEqual(50, rows['CL-HS-001']['executed'])
        self.assertEqual(0, rows['CL-HS-002']['executed'])
        self.assertIn('### Screens never executed (2)', screens.render(data))

    def test_a_widget_name_declared_twice_does_not_link_by_name(self):
        write(self.root, f'{APP}/lib/other/b.dart', 'class CartScreen extends StatelessWidget {}\n')
        self.assertEqual([], self.rows()[1]['CL-HS-002']['tests'])

    def test_only_the_last_attempt_counts_and_small_shares_are_not_zero(self):
        lines = ''.join(f'DA:{n},{int(n == 1)}\n' for n in range(1, 301))
        write(self.root, 'evidence/app-client--a1/lcov.info', 'SF:lib/b.dart\nDA:1,5\nend_of_record\n')
        write(self.root, 'evidence/app-client--a2/lcov.info',
              f'SF:lib/a.dart\n{lines}end_of_record\nSF:lib/b.dart\nDA:1,0\nend_of_record\n')
        data, rows = self.rows(evidence=self.root / 'evidence')
        self.assertGreater(rows['CL-HS-001']['executed'], 0)
        self.assertEqual(0, rows['CL-HS-002']['executed'])
        self.assertIn('| client | 3 | 2 | 1 | 0 |', screens.render(data))

    def test_an_earlier_report_is_not_used_when_the_last_attempt_left_none(self):
        write(self.root, 'evidence/app-client--a1/lcov.info', 'SF:lib/a.dart\nDA:1,1\nend_of_record\n')
        write(self.root, 'evidence/app-client--a2/meta.json', '{}')
        self.assertIsNone(self.rows(evidence=self.root / 'evidence')[1]['CL-HS-001']['executed'])

    def test_a_partly_reported_screen_has_no_share(self):
        registry = {'screens': [record('CL-HS-001', f'{APP}/lib/a.dart', f'{APP}/lib/b.dart')]}
        write(self.root, screens.REGISTRY, json.dumps(registry))
        write(self.root, 'evidence/app-client--a1/lcov.info', 'SF:lib/a.dart\nDA:1,1\nend_of_record\n')
        self.assertIsNone(self.rows(evidence=self.root / 'evidence')[1]['CL-HS-001']['executed'])


if __name__ == '__main__':
    unittest.main()
