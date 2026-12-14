-- Pro reference 8: a temporarily restricted specialist account (data verification or platform-rule
-- review). Distinct from active=false (company deactivation, ref 9): the master can still sign in
-- and contact support, but every other Pro endpoint answers 403 account_restricted. Control sets
-- and clears the flag (PUT /control/specialists/{id}/restriction); support endpoints stay available
-- because SupportService.requirePro checks only link + active. See ADR-011.
ALTER TABLE specialist ADD COLUMN restricted boolean NOT NULL DEFAULT false;
