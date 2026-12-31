"""Read-only GitHub monitor: reports open pull requests and the state of main to the AI Tower. Uses `gh api` GET only.

    AI_TOWER_OWNER_TOKEN=... python3 -m scripts.ai_tower.github_sync --repo owner/name
"""
import argparse
import json
import os
import re
import subprocess
from datetime import datetime, timezone

from scripts.ai_tower.client import Tower

AGENT = re.compile(r'ZANGAR-(?:FLUTTER-DS|HOME-SERVICES|[A-Z]+)')
UNATTRIBUTED = 'UNATTRIBUTED'


def gh(path, run=subprocess.run):
    return json.loads(run(['gh', 'api', '-X', 'GET', path], capture_output=True, text=True, check=True).stdout)


def attribute(title):
    """Only an explicit identifier at the start of a title attributes a pull request to an agent."""
    match = re.match(r'\s*\[?(' + AGENT.pattern + r')\]?(?![A-Z-])', title or '')
    return match[1] if match else UNATTRIBUTED


def pull_requests(repo, now, get=gh):
    items, page = [], 1
    while True:
        batch = get(f'repos/{repo}/pulls?state=open&per_page=100&page={page}')
        for pull in batch:
            items.append({'subject': attribute(pull['title']), 'ref': str(pull['number']),
                          'state': 'DRAFT' if pull['draft'] else 'OPEN', 'summary': pull['title'][:200],
                          'observedAt': now})
        if len(batch) < 100:
            return items
        page += 1


def main_ci(repo, now, get=gh):
    """The `main-gate` status of the head of main; anything else is not a confirmed success."""
    head = get(f'repos/{repo}/commits/main')['sha']
    statuses = get(f'repos/{repo}/commits/{head}/statuses?per_page=100')
    gate = next((s for s in statuses if s['context'] == 'main-gate'), None)  # newest first
    return [{'subject': 'main', 'ref': head, 'state': gate['state'].upper() if gate else 'NO_STATUS',
             'summary': (gate or {}).get('description') or '', 'observedAt': now}]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', required=True)
    args = parser.parse_args(argv)
    tower = Tower(os.environ.get('AI_TOWER_URL', 'http://127.0.0.1:8095'), os.environ['AI_TOWER_OWNER_TOKEN'])
    now = datetime.now(timezone.utc).isoformat()
    for kind, items in (('pull_request', pull_requests(args.repo, now)), ('main_ci', main_ci(args.repo, now))):
        tower.call('POST', '/api/v1/control/observations', {'source': 'github', 'kind': kind, 'items': items})
        print(kind, len(items))


if __name__ == '__main__':
    main()
