-- Partner-visible contact phone of a specialist (B9). Specialty and experience columns already exist
-- (V16) and are exposed by this batch; the phone is new and optional (NULL until the partner fills it in).
ALTER TABLE specialist ADD COLUMN phone text CHECK (phone ~ '^\+[1-9][0-9]{7,14}$');
