"""Run from repo root with tree-sitter 0.27.0, tree-sitter-java 0.23.5, tree-sitter-dart 0.1.0."""
import csv
import subprocess
from collections import Counter
from pathlib import Path

import tree_sitter_dart
import tree_sitter_java
from tree_sitter import Language, Parser

parsers = {ext: Parser(Language(mod.language())) for ext, mod in
           [('.dart', tree_sitter_dart), ('.java', tree_sitter_java)]}
classes = {'class_definition', 'class_declaration', 'record_declaration',
           'interface_declaration', 'enum_declaration'}
methods = {'method_declaration', 'constructor_declaration', 'function_body'}
branches = {'if_statement', 'for_statement', 'while_statement', 'do_statement',
            'enhanced_for_statement', 'catch_clause', 'ternary_expression',
            'conditional_expression', 'switch_label', 'switch_statement_case'}


def scan(node, depth, types, stats):
    kind = node.type
    if kind in classes:
        stats['classes'] += 1
        types = set()
    if types is not None and kind == 'type_identifier':
        types.add(node.text)
    if kind in methods:
        stats['methods'] += 1
        start = node.prev_named_sibling if kind == 'function_body' else node
        length = node.end_point.row - (start or node).start_point.row + 1
        stats['longest'] = max(stats['longest'], length)
    if kind in branches or kind in ('&&', '||'):
        stats['decisions'] += 1
        stats['weighted'] += depth + 1
        depth += int(kind in branches)
        stats['nesting'] = max(stats['nesting'], depth)
    for child in node.children:
        scan(child, depth, types, stats)
    if kind in classes:
        stats['max_types'] = max(stats['max_types'], len(types))


def main():
    rows, seen = {}, Counter()
    for name in sorted(subprocess.check_output(['git', 'ls-files', '-z']).decode().split(chr(0))):
        if not name or not Path(name).is_file():
            continue
        path = Path(name)
        data = path.read_bytes()
        lines = data.splitlines() if b'\0' not in data else []
        stats = Counter(bytes=len(data), lines=len(lines))
        windows = []
        if path.suffix in parsers:
            root = parsers[path.suffix].parse(data).root_node
            stats['parse_errors'] = int(root.has_error)
            scan(root, 0, None, stats)
            stats['cc'] = stats['methods'] + stats['decisions']
            code = [line.strip() for line in lines if line.strip()]
            windows = [tuple(code[i:i+10]) for i in range(len(code)-9)]
            seen.update(windows)
        rows[name] = stats, windows
    fields = 'bytes lines classes methods longest cc weighted nesting max_types repeated_windows parse_errors'.split()
    with open('inventory.csv', 'w', newline='') as output:
        writer = csv.writer(output)
        writer.writerow(['path', *fields])
        for name, (stats, windows) in rows.items():
            stats['repeated_windows'] = sum(seen[w] > 1 for w in windows)
            writer.writerow([name, *(stats[f] for f in fields)])


if __name__ == '__main__':
    main()
