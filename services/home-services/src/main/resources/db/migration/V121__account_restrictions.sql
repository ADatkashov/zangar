-- Account restrictions and appeals (Security & Trust). The enforcement state stays where it is (specialist.restricted,
-- control_client_block); these tables are the record of who restricted whom, why, until when and how it ended, plus the
-- one appeal of the restricted person. Rows are never deleted; a restriction can only be ended once and an appeal decided once.
-- The one other change allowed is erasure on account deletion: the free text goes, the history (who, when, status) stays.
CREATE TABLE account_restriction (
    id           uuid PRIMARY KEY,
    subject_type text        NOT NULL CHECK (subject_type IN ('client', 'specialist')),
    subject_id   text        NOT NULL CHECK (length(subject_id) BETWEEN 1 AND 128),
    -- Internal, never shown to the restricted person (ADR-017). Unknown only for restrictions older than this table.
    reason       text        CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
    -- Optional explanation the restricted person can read.
    party_note   text        CHECK (length(btrim(party_note)) BETWEEN 1 AND 500),
    source       text        NOT NULL CHECK (source IN ('operator', 'connection_request', 'legacy')),
    created_by   text        CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at   timestamptz NOT NULL DEFAULT clock_timestamp(),
    expires_at   timestamptz,
    lifted_at    timestamptz,
    lifted_by    text        CHECK (length(lifted_by) BETWEEN 1 AND 128),
    lift_kind    text        CHECK (lift_kind IN ('operator', 'appeal', 'expired', 'superseded')),
    lift_reason  text        CHECK (length(btrim(lift_reason)) BETWEEN 1 AND 500),
    erased_at    timestamptz,
    CHECK (source = 'legacy' OR (created_by IS NOT NULL AND (reason IS NOT NULL OR erased_at IS NOT NULL))),
    CHECK ((lifted_at IS NULL) = (lift_kind IS NULL) AND (lifted_at IS NULL) = (lifted_by IS NULL)),
    CHECK (lift_kind NOT IN ('operator', 'appeal') OR lift_reason IS NOT NULL OR erased_at IS NOT NULL)
);
CREATE UNIQUE INDEX account_restriction_active ON account_restriction (subject_type, subject_id) WHERE lifted_at IS NULL;
CREATE INDEX account_restriction_list ON account_restriction (created_at DESC, id);
CREATE INDEX account_restriction_subject ON account_restriction (subject_type, subject_id, created_at DESC);
CREATE INDEX account_restriction_due ON account_restriction (expires_at) WHERE lifted_at IS NULL AND expires_at IS NOT NULL;

CREATE TABLE restriction_appeal (
    id              uuid PRIMARY KEY,
    restriction_id  uuid        NOT NULL UNIQUE REFERENCES account_restriction (id),
    message         text        CHECK (length(btrim(message)) BETWEEN 1 AND 2000),
    created_by      text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
    status          text        NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected')),
    decided_by      text        CHECK (length(decided_by) BETWEEN 1 AND 128),
    decided_at      timestamptz,
    -- Shown to the restricted person.
    decision_reason text        CHECK (length(btrim(decision_reason)) BETWEEN 1 AND 500),
    erased_at       timestamptz,
    CHECK (message IS NOT NULL OR erased_at IS NOT NULL),
    CHECK ((status = 'pending') = (decided_at IS NULL) AND (status = 'pending') = (decided_by IS NULL)
           AND (status <> 'pending' OR decision_reason IS NULL)
           AND (status = 'pending' OR decision_reason IS NOT NULL OR erased_at IS NOT NULL))
);
CREATE INDEX restriction_appeal_pending ON restriction_appeal (created_at) WHERE status = 'pending';

CREATE FUNCTION account_restriction_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP <> 'UPDATE' THEN
        RAISE EXCEPTION '% rows are never deleted', TG_TABLE_NAME USING ERRCODE = '23000';
    END IF;
    IF NEW.erased_at IS DISTINCT FROM OLD.erased_at THEN
        IF OLD.erased_at IS NOT NULL OR num_nonnulls(NEW.reason, NEW.party_note, NEW.lift_reason) > 0
           OR (NEW.id, NEW.subject_type, NEW.subject_id, NEW.source, NEW.created_by, NEW.created_at, NEW.expires_at, NEW.lifted_at, NEW.lifted_by, NEW.lift_kind)
              IS DISTINCT FROM (OLD.id, OLD.subject_type, OLD.subject_id, OLD.source, OLD.created_by, OLD.created_at, OLD.expires_at, OLD.lifted_at, OLD.lifted_by, OLD.lift_kind) THEN
            RAISE EXCEPTION 'erasure only removes text' USING ERRCODE = '23000';
        END IF;
        RETURN NEW;
    END IF;
    -- Nothing written about an erased person is kept.
    IF OLD.erased_at IS NOT NULL THEN
        NEW.lift_reason := NULL;
    END IF;
    IF OLD.lifted_at IS NOT NULL OR NEW.lifted_at IS NULL
       OR (NEW.id, NEW.subject_type, NEW.subject_id, NEW.reason, NEW.party_note, NEW.source, NEW.created_by, NEW.created_at, NEW.expires_at)
          IS DISTINCT FROM (OLD.id, OLD.subject_type, OLD.subject_id, OLD.reason, OLD.party_note, OLD.source, OLD.created_by, OLD.created_at, OLD.expires_at) THEN
        RAISE EXCEPTION 'a restriction can only be ended once' USING ERRCODE = '23000';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER account_restriction_history BEFORE UPDATE OR DELETE ON account_restriction
    FOR EACH ROW EXECUTE FUNCTION account_restriction_guard();
CREATE TRIGGER account_restriction_no_truncate BEFORE TRUNCATE ON account_restriction
    FOR EACH STATEMENT EXECUTE FUNCTION account_restriction_guard();

CREATE FUNCTION restriction_appeal_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP <> 'UPDATE' THEN
        RAISE EXCEPTION '% rows are never deleted', TG_TABLE_NAME USING ERRCODE = '23000';
    END IF;
    IF NEW.erased_at IS DISTINCT FROM OLD.erased_at THEN
        IF OLD.erased_at IS NOT NULL OR num_nonnulls(NEW.message, NEW.decision_reason) > 0
           OR (NEW.id, NEW.restriction_id, NEW.created_by, NEW.created_at, NEW.status, NEW.decided_by, NEW.decided_at)
              IS DISTINCT FROM (OLD.id, OLD.restriction_id, OLD.created_by, OLD.created_at, OLD.status, OLD.decided_by, OLD.decided_at) THEN
            RAISE EXCEPTION 'erasure only removes text' USING ERRCODE = '23000';
        END IF;
        RETURN NEW;
    END IF;
    IF OLD.erased_at IS NOT NULL THEN
        NEW.decision_reason := NULL;
    END IF;
    IF OLD.status <> 'pending' OR NEW.status = 'pending'
       OR (NEW.id, NEW.restriction_id, NEW.message, NEW.created_by, NEW.created_at)
          IS DISTINCT FROM (OLD.id, OLD.restriction_id, OLD.message, OLD.created_by, OLD.created_at) THEN
        RAISE EXCEPTION 'an appeal is decided once' USING ERRCODE = '23000';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER restriction_appeal_history BEFORE UPDATE OR DELETE ON restriction_appeal
    FOR EACH ROW EXECUTE FUNCTION restriction_appeal_guard();
CREATE TRIGGER restriction_appeal_no_truncate BEFORE TRUNCATE ON restriction_appeal
    FOR EACH STATEMENT EXECUTE FUNCTION restriction_appeal_guard();

-- Restrictions that already exist get a record, with what is actually known: nothing is invented for specialists.
INSERT INTO account_restriction (id, subject_type, subject_id, reason, source, created_by, created_at)
SELECT gen_random_uuid(), 'client', subject, reason, 'legacy', blocked_by, blocked_at FROM control_client_block
-- A read copy (ADR-024) holds replicated blocks; the record belongs to the shard that owns them.
WHERE NOT home_is_read_copy();
INSERT INTO account_restriction (id, subject_type, subject_id, source)
SELECT gen_random_uuid(), 'specialist', id::text, 'legacy' FROM specialist WHERE restricted AND city_open(city_id);

-- A city move must know every table. The catalog is extended, not rewritten, so a redefinition that runs before this
-- migration is kept. Both tables stay where they were written.
ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_v121;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM city_move_catalog_before_v121()
    UNION ALL
    VALUES ('account_restriction'::text, 'global'::text, NULL::text, NULL::text, NULL::text),
           ('restriction_appeal', 'global', NULL, NULL, NULL)
$$;
