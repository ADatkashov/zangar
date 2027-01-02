"""`setState(() => _x = future)` returns the Future to Flutter, which throws in debug and test builds (QA-0002)."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# Any name, and any type argument on the line: record types contain parentheses.
FUTURE_FIELD = re.compile(r'\bFuture<[^;=\n]*>\??\s+(\w+)\s*[;=]')
ARROW_ASSIGN = re.compile(r'setState\(\s*\(\)\s*=>\s*(\w+)\s*=(?!=)')


def offenders(text):
    futures = set(FUTURE_FIELD.findall(text))
    return [text[:m.start()].count('\n') + 1 for m in ARROW_ASSIGN.finditer(text) if m.group(1) in futures]


class SetStateFutureTest(unittest.TestCase):
    def test_no_widget_assigns_a_future_through_an_arrow_closure(self):
        found = [f'{path.relative_to(ROOT)}:{line}' for path in sorted(ROOT.glob('*/*/lib/**/*.dart'))
                 for line in offenders(path.read_text(encoding='utf-8'))]
        self.assertEqual([], found)

    def test_the_check_tells_an_arrow_from_a_block(self):
        field = 'late Future<List<int>> _list = load();\n'
        self.assertEqual([2], offenders(field + 'setState(() => _list = load());'))
        self.assertEqual([], offenders(field + 'setState(() { _list = load(); });'))
        self.assertEqual([], offenders('int _page = 0;\nsetState(() => _page = 1);'))
        for declared in ('Future<(int, List<int>)> _pair', 'late Future<int> data', 'Future<({int a})>? _named'):
            name = declared.split()[-1]
            self.assertEqual([2], offenders(f'{declared};\nsetState(() => {name} = load());'), declared)


if __name__ == '__main__':
    unittest.main()
