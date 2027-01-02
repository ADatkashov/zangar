-- Privacy basics: which version of the terms and of the privacy policy a person accepted and when, and when they
-- exported their own data (the export rate limit). No legal text is stored. Adds two tables; no existing row changes.
-- Nothing requires an acceptance, so app builds that do not send one keep working.
SET LOCAL lock_timeout = '10s';

CREATE TABLE legal_acceptance (
    subject     text NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    document    text NOT NULL CHECK (document IN ('terms', 'privacy')),
    version     text NOT NULL CHECK (version ~ '^[A-Za-z0-9._-]{1,40}$'),
    accepted_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (subject, document, version)
);

CREATE TABLE account_data_export (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    subject     text NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    exported_at timestamptz NOT NULL
);
CREATE INDEX account_data_export_subject ON account_data_export (subject, exported_at);

-- An acceptance is never edited. It is removed only when the person's account deletion is being executed.
CREATE FUNCTION legal_acceptance_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' AND EXISTS (SELECT 1 FROM account_deletion_request r
                                    WHERE r.subject = OLD.subject AND r.status = 'pending') THEN
        RETURN OLD;
    END IF;
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
CREATE TRIGGER legal_acceptance_no_change BEFORE UPDATE OR DELETE ON legal_acceptance
    FOR EACH ROW EXECUTE FUNCTION legal_acceptance_append_only();
CREATE TRIGGER legal_acceptance_no_truncate BEFORE TRUNCATE ON legal_acceptance
    FOR EACH STATEMENT EXECUTE FUNCTION legal_acceptance_append_only();

-- Both tables are person-level data of the primary shard. The catalog of V100 is extended, not replaced.
ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_v123;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM city_move_catalog_before_v123()
    UNION ALL
    VALUES ('legal_acceptance', 'global', NULL::text, NULL::text, NULL::text),
           ('account_data_export', 'global', NULL, NULL, NULL)
$$;
