"""Export dashboard expressions for promtool without credentials or live targets."""
import json
from pathlib import Path

files = sorted(Path("dashboards").glob("*.json"))
assert len(files) == 17
rules = []
uids = set()
for path in files:
    dashboard = json.loads(path.read_text())
    assert dashboard["uid"] == path.stem and path.stem not in uids
    uids.add(path.stem)
    assert dashboard["panels"]
    for panel in dashboard["panels"]:
        assert panel["datasource"]["uid"] == "prom"
        assert panel["targets"]
        for target in panel["targets"]:
            rules.append({"record": f"panel:test{len(rules)}", "expr": target["expr"]})
print(json.dumps({"groups": [{"name": "panels", "rules": rules}]}))
