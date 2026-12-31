"""Minimal HTTP client of the AI Tower API (standard library only)."""
import json
import time
import urllib.error
import urllib.parse
import urllib.request

LOOPBACK = ('127.0.0.1', 'localhost', '::1')


class TowerError(Exception):
    def __init__(self, status, code):
        super().__init__(f'{status} {code}')
        self.status = status
        self.code = code


class Tower:
    def __init__(self, url, token, opener=None):
        parsed = urllib.parse.urlsplit(url)
        if parsed.scheme != 'https' and parsed.hostname not in LOOPBACK:
            raise ValueError('A token is sent in clear text only to a loopback address')
        self.url = url.rstrip('/')
        self.token = token
        # No environment proxy: the token must not pass through one on the way to loopback.
        self.open = opener or urllib.request.build_opener(urllib.request.ProxyHandler({})).open

    def call(self, method, path, body=None):
        data = None if body is None else json.dumps(body).encode()
        request = urllib.request.Request(self.url + path, data=data, method=method, headers={
            'Authorization': f'Bearer {self.token}', 'Content-Type': 'application/json'})
        try:
            with self.open(request, timeout=20) as response:
                raw = response.read()
        except urllib.error.HTTPError as error:
            try:
                code = json.loads(error.read()).get('code', 'error')
            except ValueError:
                code = 'error'
            raise TowerError(error.code, code) from None
        return json.loads(raw) if raw else None

    def deliver(self, method, path, body, attempts=5, sleep=time.sleep):
        """For reports that must not be lost: retries transport errors and 5xx, never a refusal."""
        for attempt in range(1, attempts + 1):
            try:
                return self.call(method, path, body)
            except TowerError as error:
                if error.status < 500 or attempt == attempts:
                    raise
            except OSError:
                if attempt == attempts:
                    raise
            sleep(2 ** attempt)
