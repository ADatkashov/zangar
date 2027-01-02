"""Compare tracked sources in two Git trees without executing code from the base."""
import argparse
import io
import posixpath
import re
import subprocess
import tarfile
from pathlib import PurePosixPath


def sources(ref):
    data = subprocess.check_output(['git', 'archive', ref, '--', '*.java', '*.dart', '*.sql'])
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        return {item.name: archive.extractfile(item).read().decode()
                for item in archive if item.isfile()}


def limit(path):
    name = PurePosixPath(path).stem.lower()
    if '/test/' in path or name.endswith(('_test', 'test', 'tests')):
        return 800
    if path.endswith('.java'):
        if name.endswith(('controller', 'controllers')):
            return 300
        if name.endswith(('dto', 'dtos', 'mapper')):
            return 250
    else:
        if name.endswith(('controller', 'repository')):
            return 400
        if name.endswith(('widget', 'widgets')):
            return 300
        if name.endswith(('model', 'models')):
            return 250
    return 500


def migration_key(path):
    match = re.fullmatch(r'(.*/db/migration)/(?:.*/)?V([0-9]+(?:[._][0-9]+)*)__.+\.sql', path)
    if match:
        version = list(map(int, re.split('[._]', match[2])))
        while len(version) > 1 and version[-1] == 0:
            version.pop()
        return match[1], tuple(version)


def changed_migrations(before, after):
    """Published versioned migrations are append-only. Templates have no deployed history."""
    return sorted(path for path, sql in before.items()
                  if path.startswith(('services/', 'platform/db-routing/src/main/resources/zangar-routing/'))
                  and '/src/main/resources/' in path
                  and migration_key(path) and after.get(path) != sql)


def dart_uris(code):
    # Include every platform alternative, even when the runner only builds Linux.
    for directive in re.finditer(r"(?m)^\s*(?:import|export|part)\s+(?!of\b)([^;]+);", code):
        yield from re.findall(r"""(?:^|\)\s*)['"]([^'"]+)['"]""", directive[1])


def imports(files):
    graph = {p: set() for p in files if p.endswith(('.java', '.dart'))}
    java = {}
    for path in graph:
        package = re.search(r'(?m)^\s*package\s+([\w.]+)\s*;', files[path])
        if path.endswith('.java') and package:
            java[package[1] + '.' + PurePosixPath(path).stem] = path
    roots = {p.split('/')[1]: '/'.join(p.split('/')[:2]) for p in graph
             if p.startswith(('apps/', 'packages/'))}
    for path, edges in graph.items():
        if path.endswith('.dart'):
            for uri in dart_uris(files[path]):
                if uri.startswith('package:'):
                    package, _, suffix = uri[8:].partition('/')
                    if package not in roots:
                        continue
                    target = roots[package] + '/lib/' + suffix
                else:
                    target = posixpath.join(posixpath.dirname(path), uri)
                edges.add(posixpath.normpath(target))
        else:
            for target in re.findall(r'(?m)^\s*import\s+(?:static\s+)?([\w.*]+)\s*;', files[path]):
                if target.endswith('.*'):
                    edges.update(p for name, p in java.items() if name.rpartition('.')[0] == target[:-2])
                while target and target not in java:
                    target = target.rpartition('.')[0]
                if target:
                    edges.add(java[target])
        edges.discard(path)
    return graph


def finish_order(graph):
    """Iterative DFS postorder for tracked files, ignoring external imports."""
    seen = set()
    order = []
    for root in graph:
        if root in seen:
            continue
        seen.add(root)
        stack = [(root, iter(graph[root]))]
        while stack:
            node, children = stack[-1]
            for child in children:
                if child in graph and child not in seen:
                    seen.add(child)
                    stack.append((child, iter(graph[child])))
                    break
            else:
                order.append(node)
                stack.pop()
    return order


def import_components(graph):
    """Kosaraju's algorithm. An edge lies on a cycle iff both ends share a component."""
    incoming = {node: [] for node in graph}
    for source, targets in graph.items():
        for target in targets:
            if target in incoming:
                incoming[target].append(source)

    component = {}
    for root in reversed(finish_order(graph)):
        if root in component:
            continue
        component[root] = root
        pending = [root]
        while pending:
            for parent in incoming[pending.pop()]:
                if parent not in component:
                    component[parent] = root
                    pending.append(parent)
    return component


def violations(files):
    result = {}
    versions = {}
    for path, code in files.items():
        key = migration_key(path)
        if key:
            if key in versions:
                raise ValueError(f'Duplicate Flyway version in {versions[key]} and {path}')
            versions[key] = path
        if path.endswith(('.dart', '.java')):
            length = len(code.splitlines())
            if length > limit(path):
                result['size', path] = length
    graph = imports(files)
    component = import_components(graph)
    for path, edges in graph.items():
        for target in edges:
            if target.startswith(('apps/', 'services/', 'platform/identity/', 'templates/')) and path.split('/')[:2] != target.split('/')[:2]:
                result['boundary', path, target] = 1
            if component.get(target) == component[path]:
                result['cycle', path, target] = 1
    return result


def regressions(before, after):
    return [(*key, before.get(key, 0), value) for key, value in after.items()
            if value > before.get(key, 0)]


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--base')
    args = parser.parse_args()
    head = sources('HEAD')
    base = sources(args.base) if args.base and args.base.strip('0') else head
    current = violations(head)
    baseline = violations(base) if base is not head else current
    changed = changed_migrations(base, head)
    for path in changed:
        print('Versioned migration changed or removed. Add a new version instead:', path)
    for kind in ('size', 'boundary', 'cycle'):
        print(kind, sum(key[0] == kind for key in current))
    errors = regressions(baseline, current)
    for error in errors:
        print(*error)
    raise SystemExit(bool(errors or changed))
