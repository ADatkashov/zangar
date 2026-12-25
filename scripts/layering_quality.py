"""Layering rules of the role-aware modular monolith (docs/engineering/BACKEND_MODULES.md).

Every backend service is checked on the working tree; there is no baseline: any finding fails.
"""
import pathlib
import re
import sys

LAYERS = ('api', 'application', 'domain', 'infrastructure')
ROLES = ('client', 'business', 'pro', 'control')
# Cross-cutting technical packages: filters, error contract, JWT/security configuration.
TECHNICAL = ('', 'web', 'security', 'config', 'shared')
COMMENTS = re.compile(r'//[^\n]*|/\*.*?\*/', re.S)
STRINGS = re.compile(r'"""(?:\\.|[^\\])*?"""|"(?:\\.|[^"\\\n])*"', re.S)
SPRING_BEAN = re.compile(r'(?m)^@(?:Service|Component|Repository|Configuration|RestController|RestControllerAdvice)\b')


def place(parts):
    """Split package segments below the service root into (module, layer, role)."""
    for index, part in enumerate(parts):
        if part in LAYERS:
            rest = parts[index + 1:]
            return '/'.join(parts[:index]), part, rest[0] if rest and rest[0] in ROLES else None
    return '/'.join(parts), None, None


def analyse(files):
    """files: {path relative to a service root package, e.g. 'booking/domain/X.java': source}."""
    classes = {}
    for path, source in files.items():
        parts = path[:-5].split('/')
        classes['.'.join(parts)] = (place(parts[:-1]), SPRING_BEAN.search(source) is not None)

    findings = []
    edges = {}
    for path, source in files.items():
        parts = path[:-5].split('/')
        module, layer, role = place(parts[:-1])
        code = STRINGS.sub('""', COMMENTS.sub(' ', source))

        def report(rule, detail):
            findings.append(f'{rule}: {path}: {detail}')

        if module in TECHNICAL and layer is None:
            continue
        if layer is None:
            report('placement', 'class outside api/application/domain/infrastructure')
            continue
        if layer != 'infrastructure' and re.search(r'\b(JdbcClient|JdbcTemplate|NamedParameterJdbcTemplate)\b', code):
            report('sql', 'JDBC access outside infrastructure')
        if layer == 'api' and re.search(r'\bTransactional\b', code):
            report('transaction', '@Transactional in the API layer')
        if layer == 'domain' and re.search(r'org\.springframework\.(web|jdbc)\b', code):
            report('domain', 'Spring web or JDBC in the domain')

        targets = set()
        for match in re.finditer(r'\bcom\.zangar\.\w+\.((?:\w+\.)*\w+)(\.\*)?', code.split(';', 1)[1]):
            segments = match[1].split('.')
            if match[2]:
                targets.update(n for n in classes if n.rsplit('.', 1)[0] == match[1])
            for length in range(len(segments), 0, -1):
                name = '.'.join(segments[:length])
                if name in classes:
                    targets.add(name)
                    break
        for name in sorted(targets):
            (to_module, to_layer, to_role), bean = classes[name]
            if to_layer is None:
                continue
            if layer == 'domain' and to_layer != 'domain':
                report('domain', f'depends on {name}')
            if layer == 'application' and to_layer == 'api':
                report('application', f'depends on the API layer: {name}')
            if layer == 'infrastructure' and (to_layer == 'api' or (to_layer == 'application' and bean)):
                report('infrastructure', f'depends on {name}')
            if layer == 'api' and to_layer == 'infrastructure':
                report('api', f'bypasses the application layer: {name}')
            if role and to_role and role != to_role and layer in ('api', 'application'):
                report('role', f'{role} depends on {to_role}: {name}')
            if to_module != module:
                edges.setdefault(module, set()).add(to_module)
                if to_layer in ('api', 'infrastructure'):
                    report('module', f'reaches into {to_module}/{to_layer}: {name}')
    findings.extend(f'cycle: modules {" <-> ".join(group)}' for group in cycles(edges))
    return findings


def cycles(edges):
    """Strongly connected module groups (Kosaraju over the small module graph)."""
    def reach(start, graph):
        seen, pending = {start}, [start]
        while pending:
            for target in graph.get(pending.pop(), ()):
                if target not in seen:
                    seen.add(target)
                    pending.append(target)
        return seen

    reverse = {}
    for source, targets in edges.items():
        for target in targets:
            reverse.setdefault(target, set()).add(source)
    groups, done = [], set()
    for node in sorted(edges):
        if node not in done:
            group = reach(node, edges) & reach(node, reverse)
            done |= group
            if len(group) > 1:
                groups.append(sorted(group))
    return groups


def service_sources(root):
    return {path.relative_to(root).as_posix(): path.read_text() for path in root.rglob('*.java')}


def main(repository=pathlib.Path('.')):
    total = 0
    for root in sorted(repository.glob('services/*/src/main/java/com/zangar/*')):
        findings = analyse(service_sources(root))
        total += len(findings)
        print(f'{root.parts[-7]}: {len(findings)} layering findings')
        for finding in findings:
            print(' ', finding)
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())
