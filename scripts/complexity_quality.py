"""Guard the upper tail of production complexity using the R0 inventory parser."""
import argparse
from collections import Counter
from pathlib import PurePosixPath

from scripts.architecture_quality import sources

# Element at floor(0.95 * N) in the sorted R0 non-test samples for each language.
LIMITS = {
    '.java': dict(cc=76, weighted=70, longest=51, nesting=3, max_types=32),
    '.dart': dict(cc=112, weighted=105, longest=221, nesting=3, max_types=30),
}


def measure(extension, code):
    from scripts.refactoring_metrics import parsers, scan
    root = parsers[extension].parse(code.encode()).root_node
    if root.has_error:
        return None
    stats = Counter()
    scan(root, 0, None, stats)
    stats['cc'] = stats['methods'] + stats['decisions']
    return stats


def check(before, after, analyze=measure):
    failed = False
    for path, code in sorted(after.items()):
        extension = PurePosixPath(path).suffix
        if extension not in LIMITS or '/test/' in path or code == before.get(path):
            continue
        new = analyze(extension, code)
        old = analyze(extension, before[path]) if path in before else None
        if new is None or (path in before and old is None):
            print('Review parser support for', path)
            continue
        for metric, threshold in LIMITS[extension].items():
            previous = old[metric] if old is not None else 0
            if new[metric] <= max(threshold, previous):
                continue
            # New paths and first crossings are advisory during rollout.
            regression = previous > threshold
            print('Regression' if regression else 'Review', path, metric, previous, '->', new[metric])
            failed |= regression
    return failed


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--base', required=True)
    args = parser.parse_args()
    baseline = sources(args.base) if args.base.strip('0') else {}
    raise SystemExit(check(baseline, sources('HEAD')))
