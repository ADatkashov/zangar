"""Run one configured component and stage its real output for the collector; `plan` prints the CI matrix.

The exit code of the tests is recorded in meta.json and returned, so a failure is never swallowed."""
import argparse
import json
import os
import shlex
import shutil
import subprocess
import sys
import time
from pathlib import Path

from scripts.quality.config import ROOT, load_components, slug

GRADLE_INIT = Path(__file__).with_name('jacoco.init.gradle')
RETRY = ROOT / 'scripts' / 'ci' / 'retry_infra.py'


def plan(components, root=ROOT):
    """Matrix per toolchain. A package or app with tests that is not configured is an error."""
    listed = {c['path'] for c in components if c['kind'] in ('flutter', 'dart')}
    present = {str(p.parent.parent.relative_to(root)) for top in ('apps', 'packages')
               for p in root.glob(f'{top}/*/test/**/*_test.dart') if p.parent.name == 'test'}
    if present - listed:
        raise SystemExit(f'tests not covered by quality/components.yaml: {sorted(present - listed)}')
    groups = {'gradle': ('gradle',), 'dart': ('flutter', 'dart'), 'python': ('unittest',)}
    return {group: [c['name'] for c in components if c['kind'] in kinds] for group, kinds in groups.items()}


def _execute(command, cwd, stdout=None):
    print('+ ' + shlex.join(map(str, command)), flush=True)
    return subprocess.run(command, cwd=cwd, stdout=stdout, check=False).returncode


def _copy(source, target):
    if source.is_file():
        shutil.copy(source, target)


def _gradle(component, directory, out):
    for stale in ('build/test-results', 'build/reports/jacoco'):
        shutil.rmtree(directory / stale, ignore_errors=True)
    extra = shlex.split(os.environ.get('QUALITY_GRADLE_ARGS', ''))
    code = _execute([sys.executable, RETRY, '--attempts', '3', '--delay', '15', '--', './gradlew', '--no-daemon',
                     *extra, '-I', GRADLE_INIT, 'test'], directory)
    (out / 'junit').mkdir()
    for result in (directory / 'build/test-results/test').glob('*.xml'):
        shutil.copy(result, out / 'junit')
    _copy(directory / 'build/reports/jacoco/test/jacocoTestReport.xml', out / 'jacoco.xml')
    return code


def _dart(component, directory, out):
    flutter = component['kind'] == 'flutter'
    shutil.rmtree(directory / 'coverage', ignore_errors=True)
    tool = 'flutter' if flutter else 'dart'
    code = _execute([tool, 'pub', 'get'], directory)
    if code:
        return code
    command = ['flutter', 'test', '--machine', '--coverage'] if flutter else ['dart', 'test', '--reporter', 'json']
    with open(out / 'machine.jsonl', 'wb') as stream:
        code = _execute(command, directory, stdout=stream)
    _copy(directory / 'coverage/lcov.info', out / 'lcov.info')
    return code


def _unittest(component, directory, out):
    (out / 'junit').mkdir()
    return _execute([sys.executable, '-m', 'scripts.quality.unittest_junit', '-s', directory,
                     '-p', component.get('pattern', 'test*.py'), '-o', out / 'junit' / 'unittest.xml'], ROOT)


RUNNERS = {'gradle': _gradle, 'flutter': _dart, 'dart': _dart, 'unittest': _unittest}


def run_component(component, results, attempt, commit):
    out = Path(results).resolve() / f"{slug(component['name'])}--a{attempt}"
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    started = time.monotonic()
    code = RUNNERS[component['kind']](component, ROOT / component['path'], out)
    meta = {'component': component['name'], 'commit': commit, 'exit_code': code,
            'duration_seconds': round(time.monotonic() - started, 1),
            'coverage_expected': component['kind'] in ('gradle', 'flutter')}
    (out / 'meta.json').write_text(json.dumps(meta), encoding='utf-8')
    return code


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('component', help='component name, or `plan`')
    parser.add_argument('--results', default='quality-results')
    parser.add_argument('--attempt', type=int, default=1)
    parser.add_argument('--commit')
    args = parser.parse_args(argv)
    components = load_components()
    if args.component == 'plan':
        for group, names in plan(components).items():
            print(f'{group}={json.dumps(names)}')
        return 0
    chosen = next((c for c in components if c['name'] == args.component), None)
    if chosen is None:
        parser.error(f'unknown component {args.component}')
    commit = args.commit or subprocess.run(['git', 'rev-parse', 'HEAD'], cwd=ROOT, capture_output=True,
                                           text=True, check=True).stdout.strip()
    return run_component(chosen, args.results, args.attempt, commit)


if __name__ == '__main__':
    sys.exit(main())
