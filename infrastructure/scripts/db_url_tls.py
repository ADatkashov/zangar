#!/usr/bin/env python3
"""Set the TLS mode of a runtime JDBC URL: db_url_tls.py verify-full|require < url > url

verify-full checks the server certificate and its host name against the JVM's trust store, as the migrator already does.
require (encrypted, unverified) is the way back. Only sslmode and sslfactory change. The URL travels over stdin and stdout."""
import sys
from urllib.parse import parse_qsl, urlencode

MODES = {"verify-full": [("sslmode", "verify-full"), ("sslfactory", "org.postgresql.ssl.DefaultJavaSSLFactory")],
         "require": [("sslmode", "require")]}


def with_tls(url, mode):
    base, _, query = url.strip().partition("?")
    if not base.startswith("jdbc:postgresql://"):
        raise ValueError("not a jdbc:postgresql URL")
    kept = [(k, v) for k, v in parse_qsl(query, keep_blank_values=True) if k not in ("sslmode", "sslfactory")]
    return base + "?" + urlencode(kept + MODES[mode], safe=".")


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in MODES:
        sys.exit(__doc__)
    try:
        sys.stdout.write(with_tls(sys.stdin.read(), sys.argv[1]))
    except ValueError as error:
        sys.exit(str(error))  # never echo the URL: it names the database host
