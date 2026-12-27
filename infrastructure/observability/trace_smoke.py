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
