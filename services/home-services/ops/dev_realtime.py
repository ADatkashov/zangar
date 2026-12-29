"""A minimal STOMP-over-WebSocket probe for the DEV smoke (standard library only): the same CONNECT, SUBSCRIBE and
signals the apps use against {HS_URL}/ws. Tokens are sent inside the STOMP frame and never printed."""
import base64, hashlib, json, os, socket, ssl, struct, time, urllib.parse

GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


class Probe:
    """One signed-in subscriber. `signals` keeps everything received, so a check can also prove an absence."""

    def __init__(self, base_url, token, timeout=60):
        url = urllib.parse.urlparse(base_url)
        secure = url.scheme == "https"
        raw = socket.create_connection((url.hostname, url.port or (443 if secure else 80)), timeout=timeout)
        self.sock = ssl.create_default_context().wrap_socket(raw, server_hostname=url.hostname) if secure else raw
        self.buffer = b""
        self.text = b""
        self.signals = []
        self._upgrade(url.netloc)
        self._stomp("CONNECT", {"accept-version": "1.2", "heart-beat": "0,0", "Authorization": "Bearer " + token})
        command, headers, _ = self._frame(time.time() + timeout)
        if command != "CONNECTED":
            raise AssertionError(f"STOMP CONNECT refused: {command} {headers.get('message')}")
        self._stomp("SUBSCRIBE", {"id": "events", "destination": "/user/queue/events"})
        self.wait(lambda s: s["topic"] == "session" and s["action"] == "ready", timeout)

    def _upgrade(self, host):
        key = base64.b64encode(os.urandom(16)).decode()
        self.sock.sendall((f"GET /ws HTTP/1.1\r\nHost: {host}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                           f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n").encode())
        while b"\r\n\r\n" not in self.buffer:
            self._fill()
        head, self.buffer = self.buffer.split(b"\r\n\r\n", 1)
        accept = base64.b64encode(hashlib.sha1((key + GUID).encode()).digest())
        if b" 101 " not in head.split(b"\r\n")[0] or accept not in head:
            raise AssertionError("WebSocket upgrade refused: " + head.split(b"\r\n")[0].decode("latin-1"))

    def _fill(self):
        chunk = self.sock.recv(65536)
        if not chunk:
            raise AssertionError("the server closed the socket")
        self.buffer += chunk

    def _take(self, size):
        while len(self.buffer) < size:
            self._fill()
        taken, self.buffer = self.buffer[:size], self.buffer[size:]
        return taken

    def _send(self, opcode, payload):
        mask = os.urandom(4)
        length = len(payload)
        head = bytes([0x80 | opcode])
        head += bytes([0x80 | length]) if length < 126 else bytes([0x80 | 126]) + struct.pack(">H", length)
        self.sock.sendall(head + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))

    def _stomp(self, command, headers):
        lines = "".join(f"{name}:{value}\n" for name, value in headers.items())
        self._send(0x1, f"{command}\n{lines}\n\0".encode())

    def _message(self):
        """The next complete data message; answers pings and joins fragments."""
        while True:
            first, second = self._take(2)
            length = second & 0x7F
            if length == 126:
                length = struct.unpack(">H", self._take(2))[0]
            elif length == 127:
                length = struct.unpack(">Q", self._take(8))[0]
            payload = self._take(length)
            opcode = first & 0x0F
            if opcode == 0x8:
                raise AssertionError("the server closed the socket")
            if opcode == 0x9:
                self._send(0xA, payload)
            elif opcode in (0x0, 0x1, 0x2):
                self.text += payload
                if first & 0x80:
                    message, self.text = self.text, b""
                    return message

    def _frame(self, deadline):
        while True:
            remaining = deadline - time.time()
            if remaining <= 0:
                raise TimeoutError
            self.sock.settimeout(remaining)
            try:
                text = self._message().decode().lstrip("\n")
            except (socket.timeout, TimeoutError):
                raise TimeoutError from None
            if not text:
                continue  # heartbeat
            head, _, body = text.partition("\n\n")
            command, *lines = head.split("\n")
            return command, dict(line.split(":", 1) for line in lines if ":" in line), body.rstrip("\0\n")

    def wait(self, matches, timeout=30):
        """The first signal (already received or still to come) that matches."""
        deadline = time.time() + timeout
        seen = 0
        while True:
            for signal in self.signals[seen:]:
                if matches(signal):
                    return signal
            seen = len(self.signals)
            try:
                command, headers, body = self._frame(deadline)
            except TimeoutError:
                raise AssertionError(f"no matching signal within {timeout}s; got {[(s['topic'], s['action']) for s in self.signals]}") from None
            if command == "ERROR":
                raise AssertionError(f"STOMP error: {headers.get('message')}")
            if command == "MESSAGE":
                self.signals.append(json.loads(body))

    def of(self, booking_id, topic=None):
        return self.wait(lambda s: (booking_id is None or s.get("bookingId") == booking_id) and (topic is None or s["topic"] == topic))

    def drain(self, seconds=3):
        try:
            self.wait(lambda s: False, seconds)
        except AssertionError as e:
            if "no matching signal" not in str(e):
                raise

    def never_heard_of(self, booking_id):
        self.drain()
        return all(s.get("bookingId") != booking_id for s in self.signals)

    def close(self):
        try:
            self.sock.close()
        except OSError:
            pass


class Crew:
    """The parties of one smoke order, listening the way their apps do, plus a customer who must hear nothing."""

    def __init__(self, base_url, call, tokens):
        self.call, self.tokens = call, tokens
        self.probes = {name: Probe(base_url, token) for name, token in tokens.items()}
        status, page = call("GET", "/api/v1/realtime/events", tokens["client"])
        assert status == 200 and page["cursor"], f"replay cursor {status} {page}"
        self.cursor = page["cursor"]

    def created(self, booking_id):
        for name in ("client", "business"):
            try:
                self.probes[name].of(booking_id, "order")
            except AssertionError as missing:
                status, page = self.call("GET", "/api/v1/realtime/events?cursor=" + urllib.parse.quote(self.cursor), self.tokens["client"])
                seen = [(e["topic"], e["action"], e.get("bookingId") == booking_id) for e in (page or {}).get("events", [])]
                raise AssertionError(f"{name}: {missing}; client replay {status} {seen}") from None
        status, page = self.call("GET", "/api/v1/realtime/events?cursor=" + urllib.parse.quote(self.cursor), self.tokens["client"])
        assert status == 200 and not page["reset"] and any(e.get("bookingId") == booking_id for e in page["events"]), f"replay {status} {page}"

    def operator_without_order_rights(self, booking_id):
        """An account with no operator assignment: REST refuses the orders, so the socket must stay silent about them."""
        status, _ = self.call("GET", f"/api/v1/control/orders/{booking_id}/details", self.tokens["unassigned"])
        assert status == 403, f"an operator without ORDERS_READ must not open an order {status}"
        assert self.probes["unassigned"].never_heard_of(booking_id), "Control without ORDERS_READ must not be told about an order"

    def support_opened(self):
        """A support request is for every operator: the Control socket must hear it."""
        self.probes["control"].of(None, "chat")

    def assigned(self, booking_id):
        self.probes["pro"].of(booking_id, "order")

    def on_the_way(self, booking_id):
        """The specialist opts in: the customer is told and can read the point; a stranger cannot."""
        path = f"/api/v1/pro/jobs/{booking_id}/location"
        status, body = self.call("PUT", path, self.tokens["pro"], {"latitude": 43.238949, "longitude": 76.889709, "accuracyMeters": 20})
        assert status == 204, f"share location {status} {body}"
        self.probes["client"].of(booking_id, "location")
        read = f"/api/v1/booking-requests/{booking_id}/master-location"
        status, seen = self.call("GET", read, self.tokens["client"])
        assert status == 200 and seen["sharing"] is True, f"customer location {status} {seen}"
        status, _ = self.call("GET", read, self.tokens["stranger"])
        assert status == 404, f"another customer must not read the location {status}"

    def arrived(self, booking_id):
        status, seen = self.call("GET", f"/api/v1/booking-requests/{booking_id}/master-location", self.tokens["client"])
        assert status == 200 and seen["sharing"] is False, f"sharing must end on arrival {status} {seen}"

    def finished(self, booking_id):
        assert self.probes["stranger"].never_heard_of(booking_id), "another customer must receive nothing about the order"
        return {name: len(probe.signals) for name, probe in self.probes.items()}

    def close(self):
        for probe in self.probes.values():
            probe.close()
