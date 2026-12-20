import unittest
from collections import Counter

from scripts.complexity_quality import check


class ComplexityTest(unittest.TestCase):
    def compare(self, before, after, path='apps/a/lib/page.dart'):
        def analyze(ext, value):
            return None if value == '?' else Counter(weighted=int(value))

        return check({path: before}, {path: after}, analyze)

    def test_first_crossing_is_advisory_then_growth_fails(self):
        self.assertFalse(self.compare('105', '106'))
        self.assertTrue(self.compare('106', '107'))
        self.assertFalse(self.compare('109', '107'))

    def test_language_specific_limits(self):
        self.assertTrue(self.compare('71', '72', 'services/a/A.java'))
        self.assertFalse(self.compare('71', '72'))

    def test_skip_tests_and_unsupported_syntax(self):
        self.assertFalse(self.compare('200', '201', 'apps/a/test/page_test.dart'))
        self.assertFalse(self.compare('200', '?'))
        self.assertFalse(self.compare('?', '201'))
