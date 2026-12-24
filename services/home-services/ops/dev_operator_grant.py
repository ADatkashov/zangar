"""DEV-only: give (or take back) the super_admin operator role of the synthetic Control test account (ADR-016).

Keycloak is only read, to find the subject of the fixture account used by the DEV screen captures; no realm role or
account is changed (ADR-007). The write is one row in control_operator plus its audit row. Prints no subject or secret."""
import os
import subprocess
from pathlib import Path

import dev_device_fixtures as df
import dev_smoke as sm


def main():
    mode = os.environ["GRANT_MODE"]
    assert mode in {"grant", "revoke"}
    assert sm.kc.REALM == "zangar-dev", "DEV realm only"
    sm.ds._install_header_and_tolerant_admin()
    account = df.account_by_name(df.OPERATOR)
    assert account and account.get("enabled"), "DEV Control fixture account not found: run device fixtures first"
    assert account.get("attributes", {}).get("phone_number") == [df.CONTROL_PHONE], "fixture phone mismatch"
    subject = account["id"]
    print(f"::add-mask::{subject}", flush=True)
    subprocess.run(
        ["psql", os.environ["ADMIN_URL"], "-X", "-q", "-v", f"subject={subject}", "-v", f"mode={mode}",
         "-v", f"run={os.environ.get('GITHUB_RUN_ID', 'local')}", "-f", str(Path(__file__).with_suffix(".sql"))],
        check=True,
    )


if __name__ == "__main__":
    main()
