-- B13 specialist invites: a partner invites a master by phone; the master confirms the number
-- through the existing Keycloak phone OTP in ZANGAR Pro and the specialist row auto-links to
-- that account (subject set, on-shift). No invite code is stored: possession of the phone is
-- proven by Identity, and the verified phone is read back through the admin seam at accept time.
ALTER TABLE specialist ADD COLUMN invite_expires_at timestamptz;
ALTER TABLE specialist ADD COLUMN invite_delivered_at timestamptz;
ALTER TABLE specialist ADD COLUMN invite_provider text CHECK (invite_provider IS NULL OR invite_provider IN ('mock'));
CREATE INDEX specialist_pending_invite_idx ON specialist (phone) WHERE subject IS NULL AND invite_expires_at IS NOT NULL;
