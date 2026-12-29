"""Check a synthetic OTLP span survives while its raw fields do not."""
import json
import secrets
import subprocess
import time
from urllib import request, error


def endpoint(service, port):
    address = subprocess.check_output(
        ["docker", "compose", "port", service, str(port)], text=True
    ).strip()
    assert address.startswith("127.0.0.1:")
    return "http://" + address


collector = endpoint("collector", 4318)
tempo = endpoint("tempo", 3200)
client = request.build_opener(request.ProxyHandler({}))
trace = secrets.token_hex(16)
marker = "synthetic-private-marker"
now = time.time_ns()
span = {
    "traceId": trace, "spanId": secrets.token_hex(8),
    "name": marker, "kind": 2,
    "startTimeUnixNano": str(now - 1000000), "endTimeUnixNano": str(now),
    "attributes": [{"key": "url.full", "value": {"stringValue": marker}}],
}
payload = {"resourceSpans": [{
    "resource": {"attributes": [{"key": "service.name", "value": {"stringValue": "test"}}]},
    "scopeSpans": [{"spans": [span]}],
}]}
req = request.Request(collector + "/v1/traces", json.dumps(payload).encode(),
                      {"Content-Type": "application/json"})
with client.open(req, timeout=5) as response:
    assert response.status == 200
for _ in range(45):
    time.sleep(2)
    try:
        with client.open(tempo + "/api/traces/" + trace, timeout=5) as response:
            data = response.read().decode()
            assert marker not in data and '"operation"' in data
            break
    except error.HTTPError as exc:
        if exc.code not in (404, 500, 503):
            raise
else:
    raise RuntimeError("No trace returned by Tempo")

# A unique, synthetic resource name isolates this test from Loki's own health logs.
from urllib.parse import urlencode

loki = endpoint("loki", 3100)
log = {
    "timeUnixNano": str(time.time_ns()),
    "severityText": "INFO", "severityNumber": 9,
    "traceId": trace, "spanId": span["spanId"],
    "body": {"stringValue": marker},
    "attributes": [{"key": "unsafe", "value": {"stringValue": marker}}],
}
logs = {"resourceLogs": [{
    "resource": {"attributes": [{"key": "service.name", "value": {"stringValue": "synthetic"}}]},
    "scopeLogs": [{"logRecords": [log]}],
}]}
with client.open(request.Request(
        collector + "/v1/logs", json.dumps(logs).encode(),
        {"Content-Type": "application/json"}), timeout=5) as response:
    assert response.status == 200
query = urlencode({"query": '{service_name="synthetic"}', "limit": 10})
for _ in range(45):
    time.sleep(2)
    try:
        with client.open(loki + "/loki/api/v1/query_range?" + query, timeout=5) as response:
            data = response.read().decode()
            assert marker not in data
            if "application_event" in data and trace in data:
                break
    except error.HTTPError as exc:
        if exc.code not in (500, 503):
            raise
else:
    raise RuntimeError("No correlated, sanitized OTLP log in Loki")
