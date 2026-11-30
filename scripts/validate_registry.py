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
            elif services[dep].get("scope") == "fixture" and spec.get("scope") != "fixture":
                errors.append(f"production dependency on fixture: {name} -> {dep}")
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

def validate_ownership(business, products, registry):
    errors = []
    groups = business["groups"]
    entries = products["products"]
    services = registry["services"]
    membership = {}
    for group, names in groups.items():
        for name in names:
            if name in membership:
                errors.append(f"duplicate product membership: {name}")
            membership[name] = group
    if set(membership) != set(entries):
        errors.append("business and product registries disagree")
    owners = set()
    for name, spec in entries.items():
        if membership.get(name) != spec["group"]:
            errors.append(f"group mismatch: {name}")
        owners.add(spec["backend"])
    actual = {name for name, spec in services.items()
              if spec["kind"] == "business" and spec.get("scope") != "fixture"}
    if owners != actual:
        errors.append("product owners and business backends disagree")
    if (len(groups), len(entries), len(actual)) != (8, 13, 10):
        errors.append("approved strategy counts changed")
    return errors

if __name__ == "__main__":
    errors = validate(yaml.safe_load(Path("architecture/service-registry.yaml").read_text()))
    errors += validate_ownership(
        yaml.safe_load(Path("architecture/business-registry.yaml").read_text()),
        yaml.safe_load(Path("architecture/product-registry.yaml").read_text()),
        yaml.safe_load(Path("architecture/service-registry.yaml").read_text()))
    if errors:
        print("\n".join(errors), file=sys.stderr)
        sys.exit(1)
    print("Service registry validation passed")
