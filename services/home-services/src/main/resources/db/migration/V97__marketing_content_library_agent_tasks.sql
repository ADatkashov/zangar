-- Marketing content library and persisted AI agent tasks (ADR-014). Expand-only: new tables, nothing existing changes.
-- Nothing here is published or sent anywhere: "scheduled" is a calendar date for people. Actors are operator subjects and the
-- texts are redacted or operator-written; no consumer data is stored. Rows are kept (no automatic retention), like mkt_ai_run.
CREATE TABLE mkt_ai_agent_task (
    id                  uuid PRIMARY KEY,
    agent               text        NOT NULL CHECK (agent ~ '^[a-z][a-z_]{2,39}$'),
    action              text        NOT NULL CHECK (action ~ '^[a-z][a-z_]{2,39}$'),
    status              text        NOT NULL CHECK (status IN ('PENDING', 'SUCCEEDED', 'FAILED')),
    brief_redacted      text        NOT NULL CHECK (length(brief_redacted) <= 2000),
    output              text        CHECK (length(output) <= 4000),
    mock                boolean     NOT NULL DEFAULT false,
    requires_approval   boolean     NOT NULL,
    injection_suspected boolean     NOT NULL,
    failure_code        text        CHECK (length(failure_code) <= 60),
    requested_by        text        NOT NULL CHECK (length(requested_by) BETWEEN 1 AND 128),
    created_at          timestamptz NOT NULL DEFAULT current_timestamp,
    completed_at        timestamptz,
    review_status       text        NOT NULL CHECK (review_status IN ('NOT_REQUIRED', 'PENDING', 'APPROVED', 'REJECTED')),
    reviewed_by         text        CHECK (length(reviewed_by) BETWEEN 1 AND 128 AND reviewed_by NOT LIKE 'agent:%'),
    reviewed_at         timestamptz,
    review_note         text        CHECK (length(review_note) <= 300),
    CHECK ((review_status IN ('APPROVED', 'REJECTED')) = (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)),
    CHECK ((review_status = 'NOT_REQUIRED') = (NOT requires_approval)),
    CHECK (review_status NOT IN ('APPROVED', 'REJECTED') OR status = 'SUCCEEDED')
);
CREATE INDEX ix_mkt_ai_agent_task_created ON mkt_ai_agent_task (created_at DESC, id);
CREATE INDEX ix_mkt_ai_agent_task_review ON mkt_ai_agent_task (review_status, created_at DESC);

CREATE FUNCTION mkt_ai_agent_task_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'mkt_ai_agent_task rows are never deleted' USING ERRCODE = '23000';
    END IF;
    IF (NEW.id, NEW.agent, NEW.action, NEW.brief_redacted, NEW.requires_approval, NEW.requested_by, NEW.created_at)
       IS DISTINCT FROM (OLD.id, OLD.agent, OLD.action, OLD.brief_redacted, OLD.requires_approval, OLD.requested_by, OLD.created_at)
       OR (OLD.status <> 'PENDING' AND (NEW.status, NEW.output, NEW.mock, NEW.failure_code)
           IS DISTINCT FROM (OLD.status, OLD.output, OLD.mock, OLD.failure_code))
       OR (OLD.review_status IN ('APPROVED', 'REJECTED') AND (NEW.review_status, NEW.reviewed_by, NEW.reviewed_at, NEW.review_note)
           IS DISTINCT FROM (OLD.review_status, OLD.reviewed_by, OLD.reviewed_at, OLD.review_note)) THEN
        RAISE EXCEPTION 'a finished or reviewed agent task is immutable' USING ERRCODE = '23000';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER mkt_ai_agent_task_guard BEFORE UPDATE OR DELETE ON mkt_ai_agent_task
    FOR EACH ROW EXECUTE FUNCTION mkt_ai_agent_task_guard();

CREATE TABLE mkt_content_item (
    id              uuid PRIMARY KEY,
    content_type    text        NOT NULL CHECK (content_type IN ('social_post', 'landing_page', 'email_copy', 'push_copy',
                                'ad_text', 'seo_aso')),
    status          text        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'review_required', 'approved', 'scheduled',
                                'rejected', 'archived')),
    current_version integer     NOT NULL DEFAULT 1 CHECK (current_version >= 1),
    scheduled_on    date,
    source_task_id  uuid        UNIQUE REFERENCES mkt_ai_agent_task (id),
    created_by      text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at      timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at      timestamptz NOT NULL DEFAULT current_timestamp,
    submitted_by    text,
    decided_by      text        CHECK (decided_by NOT LIKE 'agent:%'),
    decided_at      timestamptz,
    decision_note   text        CHECK (length(decision_note) <= 300),
    CHECK ((status = 'scheduled') = (scheduled_on IS NOT NULL)),
    CHECK (status NOT IN ('approved', 'scheduled') OR (decided_by IS NOT NULL AND decided_by <> created_by))
);
CREATE INDEX ix_mkt_content_item_list ON mkt_content_item (updated_at DESC, id);
CREATE INDEX ix_mkt_content_item_status ON mkt_content_item (status, scheduled_on);

-- One row per saved text: the content and its links as they were. Append-only.
CREATE TABLE mkt_content_version (
    item_id     uuid        NOT NULL REFERENCES mkt_content_item (id),
    version     integer     NOT NULL CHECK (version >= 1),
    name        text        NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
    variants    jsonb       NOT NULL CHECK (jsonb_typeof(variants) = 'object' AND pg_column_size(variants) <= 100000),
    cities      text[]      NOT NULL DEFAULT '{}',
    services    text[]      NOT NULL DEFAULT '{}',
    campaign_id uuid        REFERENCES mkt_campaign (id),
    author      text        NOT NULL CHECK (length(author) BETWEEN 1 AND 128),
    created_at  timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (item_id, version)
);
CREATE INDEX ix_mkt_content_version_campaign ON mkt_content_version (campaign_id) WHERE campaign_id IS NOT NULL;

CREATE TABLE mkt_content_event (
    id          bigserial PRIMARY KEY,
    item_id     uuid        NOT NULL REFERENCES mkt_content_item (id),
    action      text        NOT NULL,
    from_status text,
    to_status   text        NOT NULL,
    version     integer     NOT NULL,
    note        text        CHECK (length(note) <= 300),
    actor       text        NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX ix_mkt_content_event ON mkt_content_event (item_id, id);

CREATE FUNCTION mkt_content_history_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
CREATE TRIGGER mkt_content_version_append_only BEFORE UPDATE OR DELETE ON mkt_content_version
    FOR EACH ROW EXECUTE FUNCTION mkt_content_history_immutable();
CREATE TRIGGER mkt_content_event_append_only BEFORE UPDATE OR DELETE ON mkt_content_event
    FOR EACH ROW EXECUTE FUNCTION mkt_content_history_immutable();
