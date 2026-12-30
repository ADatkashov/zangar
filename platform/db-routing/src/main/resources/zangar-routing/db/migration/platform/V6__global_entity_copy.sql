-- Stage 5: a verified copy of the platform-wide tables that domain databases still own (docs/database/GLOBAL_COPY.md).
-- It is a staging copy only: the domain database stays the source of truth and no service reads these rows.
-- Rows are whole source rows as JSON with their identifiers unchanged; duplicates between domains are not merged.
-- Written by the migration owner through GlobalCopyCli; the runtime role gets no privilege here.
CREATE TABLE global_entity_copy (
    source_domain text        NOT NULL CHECK (source_domain ~ '^[a-z][a-z0-9_]{1,30}$'),
    table_name    text        NOT NULL CHECK (table_name ~ '^[a-z][a-z0-9_]{0,62}$'),
    row_key       jsonb       NOT NULL,
    doc           jsonb       NOT NULL,
    copied_at     timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (source_domain, table_name, row_key)
);
REVOKE ALL ON global_entity_copy FROM PUBLIC;
