"""Validate declared service topology. Requires PyYAML."""
import sys
from pathlib import Path
import yaml

def validate(doc):
    services = doc["services"]
    errors = []
    databases = {}
    for name, spec in services.items():
        db = spec.get("database")
        if db:
            if db in databases:
                errors.append(f"shared database: {name}, {databases[db]}")
            databases[db] = name
        elif spec.get("kind") != "edge":
            errors.append(f"missing database: {name}")
        for dep in spec.get("dependencies", []):
            if dep not in services:
                errors.append(f"unknown dependency: {name} -> {dep}")
            elif services[dep]["kind"] == "business":
                errors.append(f"business dependency requires explicit policy: {name} -> {dep}")
    active, done = set(), set()
    def visit(name):
        if name in active:
            errors.append(f"dependency cycle at {name}")
            return
        if name in done or name not in services:
            return
        active.add(name)
        for dep in services[name].get("dependencies", []):
            visit(dep)
        active.remove(name)
        done.add(name)
    for name in services:
        visit(name)
    return errors

if __name__ == "__main__":
    errors = validate(yaml.safe_load(Path("architecture/service-registry.yaml").read_text()))
    if errors:
        print("\n".join(errors), file=sys.stderr)
        sys.exit(1)
    print("Service registry validation passed")
