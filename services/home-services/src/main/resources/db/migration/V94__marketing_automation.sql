-- Marketing automation (trigger -> conditions -> delay -> action). Expand-only: new tables and one flag row, nothing existing is altered.
-- Subjects are pseudonymous ids only (consumer token subject, partner id, specialist id): never names, phones or addresses.

INSERT INTO mkt_feature_flag (flag_key, enabled) VALUES ('marketing.automation', false) ON CONFLICT (flag_key) DO NOTHING;

CREATE TABLE mkt_automation (
    id                uuid PRIMARY KEY,
    name              text        NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
    enabled           boolean     NOT NULL DEFAULT false,
    published_version integer     CHECK (published_version > 0),
    created_by        text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at        timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at        timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT mkt_automation_enabled_published CHECK (NOT enabled OR published_version IS NOT NULL)
);

-- Versions of a scenario. A draft is edited in place; publishing freezes it (trigger below); further edits make the next version.
CREATE TABLE mkt_automation_version (
    automation_id uuid        NOT NULL REFERENCES mkt_automation (id),
    version       integer     NOT NULL CHECK (version > 0),
    state         text        NOT NULL DEFAULT 'draft' CHECK (state IN ('draft', 'published')),
    definition    jsonb       NOT NULL CHECK (jsonb_typeof(definition) = 'object' AND pg_column_size(definition) <= 8000),
    created_by    text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    published_by  text        CHECK (published_by IS NULL OR length(published_by) BETWEEN 1 AND 128),
    published_at  timestamptz,
    PRIMARY KEY (automation_id, version)
);
CREATE UNIQUE INDEX mkt_automation_one_draft_uq ON mkt_automation_version (automation_id) WHERE state = 'draft';

CREATE FUNCTION mkt_automation_version_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.state = 'published' THEN
        RAISE EXCEPTION 'a published automation version is immutable' USING ERRCODE = '23000';
    END IF;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER mkt_automation_version_immutable BEFORE UPDATE OR DELETE ON mkt_automation_version
    FOR EACH ROW EXECUTE FUNCTION mkt_automation_version_guard();

-- Single row: the emergency stop of all scenarios.
CREATE TABLE mkt_automation_control (
    id             smallint PRIMARY KEY CHECK (id = 1),
    emergency_stop boolean     NOT NULL DEFAULT false,
    updated_by     text        NOT NULL DEFAULT 'system' CHECK (length(updated_by) BETWEEN 1 AND 128),
    updated_at     timestamptz NOT NULL DEFAULT current_timestamp
);
INSERT INTO mkt_automation_control (id) VALUES (1);

-- Execution queue. The unique key makes a scenario act at most once per subject and trigger occurrence.
CREATE TABLE mkt_automation_job (
    id              uuid PRIMARY KEY,
    automation_id   uuid        NOT NULL,
    version         integer     NOT NULL,
    subject_type    text        NOT NULL CHECK (subject_type IN ('consumer', 'partner', 'specialist')),
    subject_ref     text        NOT NULL CHECK (length(subject_ref) BETWEEN 1 AND 128),
    occurrence_key  text        NOT NULL CHECK (length(occurrence_key) BETWEEN 1 AND 120),
    status          text        NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'running', 'done', 'skipped', 'dead')),
    attempts        integer     NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    due_at          timestamptz NOT NULL,
    next_attempt_at timestamptz NOT NULL,
    locked_until    timestamptz,
    outcome         text        CHECK (outcome IS NULL OR length(outcome) <= 60),
    created_at      timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at      timestamptz NOT NULL DEFAULT current_timestamp,
    FOREIGN KEY (automation_id, version) REFERENCES mkt_automation_version (automation_id, version),
    CONSTRAINT mkt_automation_job_once UNIQUE (automation_id, subject_ref, occurrence_key)
);
CREATE INDEX idx_mkt_automation_job_due ON mkt_automation_job (automation_id, next_attempt_at) WHERE status IN ('pending', 'running');
CREATE INDEX idx_mkt_automation_job_dead ON mkt_automation_job (updated_at) WHERE status = 'dead';

-- Append-only run history: one row per scenario run that did something. Counts only.
CREATE TABLE mkt_automation_run (
    id            uuid PRIMARY KEY,
    automation_id uuid        NOT NULL REFERENCES mkt_automation (id),
    version       integer     NOT NULL,
    actor_subject text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    enrolled      integer     NOT NULL CHECK (enrolled >= 0),
    sent          integer     NOT NULL CHECK (sent >= 0),
    tasks_created integer     NOT NULL CHECK (tasks_created >= 0),
    skipped       integer     NOT NULL CHECK (skipped >= 0),
    deferred      integer     NOT NULL CHECK (deferred >= 0),
    failed        integer     NOT NULL CHECK (failed >= 0),
    dead          integer     NOT NULL CHECK (dead >= 0),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_mkt_automation_run ON mkt_automation_run (automation_id, created_at DESC);

-- Internal follow-up work for operators (business and specialist scenarios send nothing to anybody).
CREATE TABLE mkt_followup_task (
    id            uuid PRIMARY KEY,
    automation_id uuid        NOT NULL REFERENCES mkt_automation (id),
    job_id        uuid        NOT NULL UNIQUE REFERENCES mkt_automation_job (id),
    subject_type  text        NOT NULL CHECK (subject_type IN ('partner', 'specialist')),
    subject_ref   text        NOT NULL CHECK (length(subject_ref) BETWEEN 1 AND 128),
    title         text        NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 160),
    status        text        NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'done', 'dismissed')),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    closed_by     text        CHECK (closed_by IS NULL OR length(closed_by) BETWEEN 1 AND 128),
    closed_at     timestamptz
);
CREATE INDEX idx_mkt_followup_task_status ON mkt_followup_task (status, created_at DESC);
