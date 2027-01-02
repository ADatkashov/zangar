-- Company logo of an approved partner (BZ-V3-131). Companies that came through onboarding keep their first logo on the
-- application row, which the profile falls back to; companies created by Control had nowhere to store one.
ALTER TABLE partner ADD COLUMN logo_key text CHECK (length(logo_key) BETWEEN 1 AND 500);
