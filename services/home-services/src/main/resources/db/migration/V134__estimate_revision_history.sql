-- A revision of an open estimate used to overwrite the price and the lines the customer had already seen.
-- Each earlier version is appended here, newest last. No new table, so no new grants or city-table plumbing.
ALTER TABLE estimate ADD COLUMN previous_revisions jsonb NOT NULL DEFAULT '[]'::jsonb;
