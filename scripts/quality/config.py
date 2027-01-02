"""Loading of quality/components.yaml, shared by the runner, the collector and the gate."""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
COMPONENTS = ROOT / 'quality' / 'components.yaml'
KINDS = ('gradle', 'flutter', 'dart', 'unittest')


def slug(name):
    return name.replace(':', '-').replace('/', '-')


def load_components(path=COMPONENTS):
    entries = yaml.safe_load(Path(path).read_text(encoding='utf-8'))['components']
    seen = set()
    for entry in entries:
        if entry['kind'] not in KINDS or not isinstance(entry.get('required'), bool):
            raise ValueError(f"component {entry.get('name')}: kind must be one of {KINDS} and required a boolean")
        if slug(entry['name']) in seen:
            raise ValueError(f"duplicate component {entry['name']}")
        seen.add(slug(entry['name']))
    return entries
