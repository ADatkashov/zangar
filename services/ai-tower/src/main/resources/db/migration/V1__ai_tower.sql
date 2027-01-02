-- ZANGAR AI Tower: registry, tasks, runs, governance, collaboration, observations.
CREATE TABLE agent (
    id            text PRIMARY KEY CHECK (id ~ '^ZANGAR-[A-Z0-9-]+$'),
    display_name  text NOT NULL,
    role          text NOT NULL,
    department    text NOT NULL,
    floor         int  NOT NULL CHECK (floor BETWEEN 1 AND 8),
    manager_id    text REFERENCES agent (id) DEFERRABLE INITIALLY DEFERRED,
    description   text NOT NULL,
    competencies  text[] NOT NULL,
    paths         text[] NOT NULL,
    tools         text[] NOT NULL,
    runtime       text NOT NULL CHECK (runtime IN ('CLAUDE_CODE', 'CLOUD_SESSION', 'NONE', 'DEMO')),
    paused        boolean NOT NULL DEFAULT false,
    instructions_version int NOT NULL DEFAULT 1
);

CREATE TABLE principal (
    id          uuid PRIMARY KEY,
    name        text NOT NULL UNIQUE,
    token_hash  text NOT NULL UNIQUE,
    agent_ids   text[] NOT NULL,
    created_at  timestamptz NOT NULL,
    revoked_at  timestamptz,
    last_seen_at timestamptz,
    runtimes    text
);

CREATE TABLE task (
    id            uuid PRIMARY KEY,
    seq           bigint GENERATED ALWAYS AS IDENTITY,
    type          text NOT NULL,
    title         text NOT NULL,
    description   text NOT NULL,
    initiator     text NOT NULL,
    assignee_id   text REFERENCES agent (id),
    parent_id     uuid REFERENCES task (id),
    depth         int  NOT NULL CHECK (depth BETWEEN 0 AND 3),
    priority      int  NOT NULL CHECK (priority BETWEEN 0 AND 3),
    acceptance    text NOT NULL,
    resources     text[] NOT NULL,
    risk          text NOT NULL,
    status        text NOT NULL,
    blocker       text,
    attempts      int NOT NULL DEFAULT 0,
    not_before    timestamptz,
    created_at    timestamptz NOT NULL,
    updated_at    timestamptz NOT NULL
);
CREATE INDEX task_queue ON task (status, priority, seq);

CREATE TABLE task_dependency (
    task_id       uuid NOT NULL REFERENCES task (id),
    depends_on_id uuid NOT NULL REFERENCES task (id),
    PRIMARY KEY (task_id, depends_on_id),
    CHECK (task_id <> depends_on_id)
);

CREATE TABLE run (
    id           uuid PRIMARY KEY,
    task_id      uuid NOT NULL REFERENCES task (id),
    agent_id     text NOT NULL REFERENCES agent (id),
    principal_id uuid NOT NULL REFERENCES principal (id),
    lease_token  uuid NOT NULL,
    lease_until  timestamptz NOT NULL,
    state        text NOT NULL CHECK (state IN ('CLAIMED', 'ACKNOWLEDGED', 'SUCCEEDED', 'FAILED', 'CANCELLED', 'EXPIRED')),
    cancel_requested boolean NOT NULL DEFAULT false,
    session_id   text,
    summary      text,
    evidence     text[],
    error_code   text,
    cost_usd     numeric(12, 6),
    cost_basis   text NOT NULL DEFAULT 'UNKNOWN',
    started_at   timestamptz NOT NULL,
    finished_at  timestamptz
);
-- One live run per task and per agent, enforced by the database.
CREATE UNIQUE INDEX run_live_task ON run (task_id) WHERE state IN ('CLAIMED', 'ACKNOWLEDGED');
CREATE UNIQUE INDEX run_live_agent ON run (agent_id) WHERE state IN ('CLAIMED', 'ACKNOWLEDGED');

CREATE TABLE review (
    id        uuid PRIMARY KEY,
    task_id   uuid NOT NULL REFERENCES task (id),
    run_id    uuid REFERENCES run (id),
    reviewer  text NOT NULL,
    verdict   text NOT NULL CHECK (verdict IN ('APPROVED', 'REJECTED')),
    note      text NOT NULL,
    created_at timestamptz NOT NULL
);

CREATE TABLE approval (
    id          uuid PRIMARY KEY,
    task_id     uuid NOT NULL REFERENCES task (id),
    operation   text NOT NULL,
    params_hash text NOT NULL,
    limit_usd   numeric(12, 2) NOT NULL DEFAULT 0,
    status      text NOT NULL CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED', 'CONSUMED')),
    requested_at timestamptz NOT NULL,
    decided_at  timestamptz,
    expires_at  timestamptz,
    note        text
);

CREATE TABLE control_state (
    id             boolean PRIMARY KEY DEFAULT true CHECK (id),
    emergency_stop boolean NOT NULL,
    reason         text,
    changed_at     timestamptz NOT NULL
);
INSERT INTO control_state (emergency_stop, changed_at) VALUES (false, now());

CREATE TABLE message (
    id              uuid PRIMARY KEY,
    seq             bigint GENERATED ALWAYS AS IDENTITY,
    sender          text NOT NULL,
    recipient       text NOT NULL,
    type            text NOT NULL,
    priority        int  NOT NULL,
    subject         text NOT NULL,
    body            text NOT NULL,
    task_id         uuid REFERENCES task (id),
    reply_to        uuid REFERENCES message (id),
    thread_depth    int  NOT NULL,
    idempotency_key text NOT NULL,
    status          text NOT NULL CHECK (status IN ('PENDING', 'DELIVERED', 'ACKNOWLEDGED')),
    created_at      timestamptz NOT NULL,
    delivered_at    timestamptz,
    acknowledged_at timestamptz,
    UNIQUE (sender, idempotency_key)
);
CREATE INDEX message_inbox ON message (recipient, status, seq);

CREATE TABLE decision (
    id            uuid PRIMARY KEY,
    category      text NOT NULL,
    question      text NOT NULL,
    question_key  text NOT NULL,
    context       text NOT NULL,
    options       text[] NOT NULL,
    recommendation text,
    initiator     text NOT NULL,
    responsible   text NOT NULL,
    task_id       uuid REFERENCES task (id),
    answer        text,
    rationale     text,
    decided_by    text,
    created_at    timestamptz NOT NULL,
    decided_at    timestamptz
);
CREATE UNIQUE INDEX decision_question ON decision (question_key);

CREATE TABLE observation (
    subject     text NOT NULL,
    source      text NOT NULL,
    kind        text NOT NULL,
    ref         text NOT NULL,
    state       text NOT NULL,
    summary     text NOT NULL,
    observed_at timestamptz NOT NULL,
    received_at timestamptz NOT NULL,
    PRIMARY KEY (subject, source, kind, ref)
);

CREATE TABLE audit_log (
    id      bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    at      timestamptz NOT NULL,
    actor   text NOT NULL,
    action  text NOT NULL,
    target  text NOT NULL,
    detail  text NOT NULL
);
CREATE FUNCTION audit_is_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'audit_log is append-only';
END $$;
CREATE TRIGGER audit_no_change BEFORE UPDATE OR DELETE OR TRUNCATE ON audit_log
    FOR EACH STATEMENT EXECUTE FUNCTION audit_is_append_only();
