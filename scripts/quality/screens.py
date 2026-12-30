"""Screen coverage matrix: which registered screens have a test that touches their code.

Screens come from docs/design-system/registry/screens.json (owned by the design registry, not edited here). A test is
linked to a screen when it imports one of the screen's files or names a public widget declared there. This is static:
a screen reached only by pumping its parent counts as unlinked, and a link does not prove the screen is asserted on.
Signals (captures, dark theme, kk/en, text scale) describe the linked test files, not the screen itself.
With --evidence (downloaded nightly results) the app's lcov adds the share of each screen's lines that tests executed,
which also sees screens reached through a parent.
"""
import argparse
import json
import re
from pathlib import Path

from scripts.quality.config import ROOT

REGISTRY = 'docs/design-system/registry/screens.json'
DOC = 'docs/quality/SCREEN_COVERAGE.md'
APPS = ('client', 'business', 'pro', 'control')

WIDGET = re.compile(r'^(?:final\s+)?class\s+([A-Z]\w*)(?:<[^>]*>)?\s+extends\s+'
                    r'(?:StatelessWidget|StatefulWidget|ConsumerWidget|ConsumerStatefulWidget)\b', re.M)
IMPORT = re.compile(r'''^\s*import\s+['"]([^'"]+)['"]''', re.M)
SIGNALS = {
    'capture': re.compile(r'matchesGoldenFile|\bshot\w*\(|captureImage|toImage\('),
    'dark': re.compile(r'Brightness\.dark|ThemeMode\.dark|AppTheme\.dark|\bdark:\s*true'),
    'kk': re.compile(r'''Locale\(\s*['"]kk['"]|['"]kk['"]'''),
    'en': re.compile(r'''Locale\(\s*['"]en['"]|['"]en['"]'''),
    'textScale': re.compile(r'textScale'),
}


def _read(path):
    return path.read_text(encoding='utf-8', errors='replace')


def test_files(root):
    files = []
    for pattern in ('apps/*/test/**/*.dart', 'apps/*/integration_test/**/*.dart', 'packages/*/test/**/*.dart'):
        files.extend(root.glob(pattern))
    return {p.relative_to(root).as_posix(): _read(p) for p in sorted(files)}


def _resolve(test_path, uri):
    """Repository path of a Dart import made by a test file, or None for SDK and third party imports."""
    if uri.startswith('package:'):
        package, _, rest = uri[len('package:'):].partition('/')
        folder = 'apps' if package in {f'zangar_{a}' for a in APPS} else 'packages'
        return f'{folder}/{package}/lib/{rest}'
    if uri.startswith('dart:'):
        return None
    parts = test_path.split('/')[:-1]
    for piece in uri.split('/'):
        if piece == '..':
            parts = parts[:-1]
        elif piece != '.':
            parts.append(piece)
    return '/'.join(parts)


def link(root, sources, tests, imports):
    """Test files that import one of `sources` or name a public widget declared in them."""
    widgets = set()
    for source in sources:
        path = root / source
        if path.is_file():
            widgets.update(WIDGET.findall(_read(path)))
    names = re.compile(r'\b(' + '|'.join(sorted(widgets)) + r')\b') if widgets else None
    package = {s.split('/')[1] for s in sources if s.count('/') > 1}
    linked = []
    for test_path, text in tests.items():
        if imports[test_path] & set(sources):
            linked.append(test_path)
        # A widget name alone only counts inside the same app or package: several apps declare e.g. `HomeScreen`.
        elif names and test_path.split('/')[1] in package and names.search(text):
            linked.append(test_path)
    return linked


def signals(linked, tests):
    return sorted(name for name, rx in SIGNALS.items() if any(rx.search(tests[t]) for t in linked))


def unregistered(root, registered):
    """Widgets named *Screen or *Page in app code whose file no registry record lists."""
    found = []
    for path in sorted(root.glob('apps/*/lib/**/*.dart')):
        relative = path.relative_to(root).as_posix()
        if relative in registered:
            continue
        found.extend({'file': relative, 'widget': name}
                     for name in WIDGET.findall(_read(path)) if name.endswith(('Screen', 'Page')))
    return found


def executed_lines(evidence):
    """{repository path: (lines hit, lines)} from every app lcov.info under the evidence folder."""
    hits = {}
    for report in sorted(Path(evidence).rglob('lcov.info')):
        app = next((a for a in APPS for part in report.parts if part.startswith(f'app-{a}--')), None)
        if app is None:
            continue
        source = None
        for line in _read(report).splitlines():
            if line.startswith('SF:'):
                source = f'apps/zangar_{app}/{line[3:]}'
            elif line.startswith('DA:') and source:
                number, count = line[3:].split(',')[:2]
                hits.setdefault(source, {})
                hits[source][number] = max(int(count), hits[source].get(number, 0))
    return {path: (sum(1 for c in lines.values() if c), len(lines)) for path, lines in hits.items()}


def _percent(sources, app, hits):
    """Executed share of a screen's lines; None when the app has no coverage report, so absence is not zero."""
    if not sources or not any(p.startswith(f'apps/zangar_{app}/') for p in hits):
        return None
    covered = sum(hits.get(s, (0, 0))[0] for s in sources)
    total = sum(hits.get(s, (0, 0))[1] for s in sources)
    return round(100 * covered / total) if total else 0


def matrix(root=ROOT, evidence=None):
    hits = executed_lines(evidence) if evidence else {}
    records = json.loads(_read(root / REGISTRY))['screens']
    tests = test_files(root)
    imports = {t: {r for r in (_resolve(t, u) for u in IMPORT.findall(text)) if r} for t, text in tests.items()}
    rows = []
    for record in records:
        sources = [s for s in record['flutter'] if s.endswith('.dart')]
        existing = [s for s in sources if (root / s).is_file()]
        linked = link(root, existing, tests, imports) if existing else []
        rows.append({'id': record['id'], 'app': record['app'], 'title': record['title'], 'status': record['status'],
                     'sources': existing, 'missingSources': sorted(set(sources) - set(existing)),
                     'tests': linked, 'signals': signals(linked, tests),
                     'executed': _percent(existing, record['app'], hits)})
    registered = {s for record in records for s in record['flutter']}
    return {'screens': rows, 'unregistered': unregistered(root, registered)}


def _count(rows, predicate):
    return sum(1 for row in rows if predicate(row))


def render(data):
    lines = ['# Screen coverage', '',
             '<!-- Generated by python -m scripts.quality.screens write. Do not edit by hand. -->', '',
             'Screens and statuses come from `docs/design-system/registry/screens.json`. **Linked** means a test imports',
             'the screen\'s file or names a widget declared in it. It is a static check: a screen reached only through its',
             'parent shows as unlinked, and a link does not prove the screen is asserted on. The last five columns count',
             'linked screens whose tests mention that signal. No column is evidence of a run on a device or on DEV.', '',
             '| App | Records | With code | Linked | Unlinked | Capture | Dark | kk | en | Text scale |',
             '|---|---|---|---|---|---|---|---|---|---|']
    for app in APPS:
        rows = [r for r in data['screens'] if r['app'] == app]
        cells = [len(rows), _count(rows, lambda r: r['sources']), _count(rows, lambda r: r['tests']),
                 _count(rows, lambda r: r['sources'] and not r['tests'])]
        cells += [_count(rows, lambda r, s=s: s in r['signals']) for s in SIGNALS]
        lines.append(f'| {app} | ' + ' | '.join(map(str, cells)) + ' |')
    measured = [app for app in APPS if any(r['app'] == app and r['executed'] is not None for r in data['screens'])]
    if measured:
        lines += ['', '## Lines executed by tests', '',
                  'Share of the lines in each screen\'s files that the app\'s test run executed (lcov).', '',
                  '| App | Measured screens | Never executed | Under 50% | 50% and more |', '|---|---|---|---|---|']
        for app in measured:
            values = [r['executed'] for r in data['screens'] if r['app'] == app and r['executed'] is not None]
            lines.append(f'| {app} | {len(values)} | {values.count(0)} | {sum(0 < v < 50 for v in values)} | '
                         f'{sum(v >= 50 for v in values)} |')
        never = [r for r in data['screens'] if r['executed'] == 0]
        lines += ['', f'### Screens never executed ({len(never)})', '']
        lines += [f"- `{r['id']}` {r['title']}: {', '.join(f'`{s}`' for s in r['sources'])}" for r in never]
    gaps = [r for r in data['screens'] if r['sources'] and not r['tests']]
    lines += ['', f'## Screens with code and no linked test ({len(gaps)})', '']
    lines += [f"- `{r['id']}` {r['title']} ({r['status']}): {', '.join(f'`{s}`' for s in r['sources'])}" for r in gaps]
    missing = [r for r in data['screens'] if r['missingSources']]
    lines += ['', f'## Records pointing at files that no longer exist ({len(missing)})', '']
    lines += [f"- `{r['id']}`: {', '.join(f'`{s}`' for s in r['missingSources'])}" for r in missing]
    lines += ['', f"## Screen widgets in files the registry does not list ({len(data['unregistered'])})", '']
    lines += [f"- `{item['widget']}` in `{item['file']}`" for item in data['unregistered']]
    return '\n'.join(lines) + '\n'


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('command', choices=('write', 'print', 'json'))
    parser.add_argument('--out', type=Path, help='output file for write (default: ' + DOC + ')')
    parser.add_argument('--evidence', type=Path, help='folder with nightly results, for executed line shares')
    args = parser.parse_args(argv)
    data = matrix(evidence=args.evidence)
    if args.command == 'json':
        print(json.dumps(data, ensure_ascii=False, indent=1))
    elif args.command == 'print':
        print(render(data), end='')
    else:
        (args.out or ROOT / DOC).write_text(render(data), encoding='utf-8')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
