"""Self-contained HTML and Markdown views of a summary. Every value from test output is escaped."""
from html import escape

STYLE = """
:root{color-scheme:light dark;--bg:#fff;--fg:#1b1f24;--line:#d0d7de;--bad:#b42318;--ok:#067647;--warn:#9a6700}
@media(prefers-color-scheme:dark){:root{--bg:#0f1115;--fg:#e6e8eb;--line:#30363d;--bad:#ff7b72;--ok:#56d364;--warn:#e3b341}}
body{background:var(--bg);color:var(--fg);font:14px/1.5 system-ui,sans-serif;margin:24px;max-width:1100px}
table{border-collapse:collapse;width:100%;margin:8px 0 24px}th,td{border:1px solid var(--line);padding:4px 8px;text-align:left}
.passed{color:var(--ok)}.failed,.error{color:var(--bad)}.missing{color:var(--warn)}
td{overflow-wrap:anywhere}pre{white-space:pre-wrap;margin:0}
"""


def _coverage(component):
    coverage = component['coverage']
    if not coverage or coverage['percent'] is None:
        return 'n/a'
    return f"{coverage['percent']}% ({coverage['lines_covered']}/{coverage['lines_total']})"


def _table(head, rows):
    if not rows:
        return '<p>None.</p>'
    header = ''.join(f'<th>{escape(h)}</th>' for h in head)
    body = ''.join('<tr>' + ''.join(f'<td>{cell}</td>' for cell in row) + '</tr>' for row in rows)
    return f'<table><tr>{header}</tr>{body}</table>'


def _cells(component):
    totals = component['totals']
    status = escape(component['status'])
    return [escape(component['name']), 'yes' if component['required'] else 'no',
            f'<span class="{status}">{status}</span>', str(totals['tests']), str(totals['failed']),
            str(totals['skipped']), f"{component['duration_seconds']} s", escape(_coverage(component))]


def _tests(summary, keep):
    return [(c['name'], t) for c in summary['components'] for t in c['tests'] if keep(t)]


def render_html(summary):
    total = summary['totals']
    failed = [[escape(n), escape(t['id']), f"<pre>{escape(t.get('message', ''))}</pre>"]
              for n, t in _tests(summary, lambda t: t['outcome'] == 'failed')]
    retried = [[escape(n), escape(t['id']), escape(t['outcome'])]
               for n, t in _tests(summary, lambda t: t.get('first_attempt_failed'))]
    retried += [[escape(c['name']), escape(i), 'no record in the last attempt']
                for c in summary['components'] for i in c.get('earlier_only_failures', [])]
    skipped = [[escape(n), escape(t['id'])] for n, t in _tests(summary, lambda t: t['outcome'] == 'skipped')]
    problems = [[escape(c['name']), f"attempt {a['attempt']}", escape(p)]
                for c in summary['components'] for a in c['attempts'] for p in a['problems']]
    problems += [[escape(c['name']), '-', escape(p)] for c in summary['components']
                 if not c['attempts'] for p in c['problems']]
    head = ['Component', 'Required', 'Status', 'Tests', 'Failed', 'Skipped', 'Duration', 'Line coverage']
    return (
        '<!doctype html><html lang="en"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; style-src 'unsafe-inline'\">"
        f'<title>ZANGAR quality report</title><style>{STYLE}</style></head><body>'
        f"<h1>ZANGAR quality report</h1><p>Commit <code>{escape(summary['commit'])}</code>, "
        f"generated {escape(summary['generated_at'])}. {total['tests']} tests: {total['passed']} passed, "
        f"{total['failed']} failed, {total['skipped']} skipped; {total['components_not_passed']} of "
        f"{total['components']} components not passed.</p>"
        f"<h2>Components</h2>{_table(head, [_cells(c) for c in summary['components']])}"
        f"<h2>Failed tests</h2>{_table(['Component', 'Test', 'Message'], failed)}"
        f"<h2>Failed on a first attempt</h2>{_table(['Component', 'Test', 'Final outcome'], retried)}"
        f"<h2>Problems</h2>{_table(['Component', 'Attempt', 'Problem'], problems)}"
        f"<h2>Skipped tests</h2><details><summary>{len(skipped)} skipped</summary>"
        f"{_table(['Component', 'Test'], skipped)}</details></body></html>")


def _md(value):
    return str(value).replace('&', '&amp;').replace('<', '&lt;').replace('|', '\\|').replace('\n', ' ')


def render_markdown(summary):
    total = summary['totals']
    lines = [f"### Quality summary for `{_md(summary['commit'][:12])}`", '',
             f"tests={total['tests']} passed={total['passed']} failed={total['failed']} "
             f"skipped={total['skipped']} components_not_passed={total['components_not_passed']}", '',
             '| component | status | tests | failed | skipped | coverage |', '|---|---|---|---|---|---|']
    for c in summary['components']:
        t = c['totals']
        lines.append(f"| {_md(c['name'])} | {c['status']} | {t['tests']} | {t['failed']} | {t['skipped']} "
                     f"| {_coverage(c)} |")
    return '\n'.join(lines) + '\n'
