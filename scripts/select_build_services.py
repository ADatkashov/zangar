import json
import re
import sys
from pathlib import Path
import yaml

def select(affected, services, root=Path("services")):
    selected = []
    for name, spec in services.items():
        if not re.fullmatch(r"[a-z][a-z0-9-]*", name):
            raise ValueError(f"Invalid service name: {name}")
        directory = root / name
        state = spec.get("implementation", "planned")
        if state not in {"planned", "pilot", "implemented", "platform", "own-pipeline"}:
            raise ValueError(f"Unknown implementation state: {name}")
        if state == "platform":  # built and released by its own pipeline under platform/<name>/
            if directory.exists():
                raise ValueError(f"Platform component must not live under services/: {name}")
            continue
        if state == "own-pipeline":  # Spring/PostgreSQL service under services/<name>/ with its own workflow; not a fixture build
            if not (directory / "Dockerfile").is_file() or (directory / "build.sh").exists():
                raise ValueError(f"Own-pipeline service needs a Dockerfile and no fixture build.sh: {name}")
            continue
        if state == "planned":
            if directory.is_dir() and (directory / "build.sh").exists():
                raise ValueError(f"Undeclared buildable service: {name}")
            continue
        for required in ("build.sh", "Dockerfile"):
            if not (directory / required).is_file():
                raise ValueError(f"Missing {required}: {name}")
        if name in affected:
            selected.append(name)
    return sorted(selected)

if __name__ == "__main__":
    registry = yaml.safe_load(Path("architecture/service-registry.yaml").read_text())
    print(json.dumps(select(set(json.loads(sys.argv[1])), registry["services"])))
