-- Global Company Identity (ADR-025). One company, any number of independent domain profiles. Domain identifiers are
-- kept unchanged; business data stays in the domain. Companies are never merged by name or slug: only an explicit,
-- audited link moves a profile.

CREATE TABLE company (
    id              uuid PRIMARY KEY,
    -- NULL when no live profile is left.
    name            text        CHECK (char_length(btrim(name)) BETWEEN 1 AND 200),
    -- Set by Control: profile names no longer replace it.
    name_overridden boolean     NOT NULL DEFAULT false,
    deactivated     boolean     NOT NULL DEFAULT false,
    merged_into     uuid        REFERENCES company (id),
    -- Digest of the state last published, so that an unchanged company is not published again.
    published       text,
    version         integer     NOT NULL DEFAULT 1,
    created_at      timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at      timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE TABLE company_profile (
    domain            text        NOT NULL CHECK (domain IN ('home', 'beauty')),
    -- partner.id of the domain.
    profile_id        uuid        NOT NULL,
    company_id        uuid        NOT NULL REFERENCES company (id),
    -- The company created for this profile; unlinking returns it there.
    origin_company_id uuid        NOT NULL REFERENCES company (id),
    name              text        CHECK (char_length(btrim(name)) BETWEEN 1 AND 200),
    city_slug         text        CHECK (city_slug ~ '^[a-z][a-z-]{1,39}$'),
    -- The same key as in the domains and the city registry; no FK, a domain city may not be registered yet.
    city_id           uuid        GENERATED ALWAYS AS (city_id_of(city_slug)) STORED,
    active            boolean     NOT NULL,
    -- Keycloak subjects of the domain members. Roles stay in the domain.
    members           text[]      NOT NULL DEFAULT '{}',
    -- WITHDRAWN: import rolled back, may return. ERASED: final.
    state             text        NOT NULL CHECK (state IN ('LIVE', 'WITHDRAWN', 'ERASED')),
    -- True once the domain itself has reported the profile: an import does not overwrite it.
    synced            boolean     NOT NULL DEFAULT false,
    version           integer     NOT NULL DEFAULT 1,
    updated_at        timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (domain, profile_id),
    CHECK (state = 'LIVE' OR (name IS NULL AND members = '{}' AND city_slug IS NULL))
);
CREATE INDEX idx_company_profile_company ON company_profile (company_id);
CREATE INDEX idx_company_profile_members ON company_profile USING gin (members);

CREATE TABLE company_import (
    id             uuid PRIMARY KEY,
    source         text        NOT NULL CHECK (source IN ('home', 'beauty')),
    row_count      integer     NOT NULL,
    checksum       text        NOT NULL,
    status         text        NOT NULL CHECK (status IN ('APPLIED', 'ROLLED_BACK')),
    created_by     text        NOT NULL,
    created_at     timestamptz NOT NULL DEFAULT current_timestamp,
    rolled_back_at timestamptz
);
CREATE TABLE company_import_item (
    import_id     uuid    NOT NULL REFERENCES company_import (id),
    domain        text    NOT NULL,
    profile_id    uuid    NOT NULL,
    created       boolean NOT NULL,
    -- The values replaced; removed when the profile is erased.
    previous      jsonb,
    version_after integer NOT NULL,
    PRIMARY KEY (import_id, domain, profile_id),
    FOREIGN KEY (domain, profile_id) REFERENCES company_profile (domain, profile_id)
);
CREATE INDEX idx_company_import_item_profile ON company_import_item (domain, profile_id);

-- Explicit changes of company identity. Append-only; identifiers, the operator and the stated reason only.
CREATE TABLE company_audit (
    id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor           text        NOT NULL,
    action          text        NOT NULL,
    company_id      uuid        NOT NULL,
    from_company_id uuid,
    domain          text,
    profile_id      uuid,
    reason          text        CHECK (char_length(reason) <= 500),
    created_at      timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_company_audit_company ON company_audit (company_id, id);
CREATE FUNCTION company_audit_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'company_audit is append-only';
END $$;
CREATE TRIGGER company_audit_no_change BEFORE UPDATE OR DELETE ON company_audit
    FOR EACH ROW EXECUTE FUNCTION company_audit_append_only();
