-- A/B experiments: assignment is deterministic (hash of experiment + subject) and stored append-only; variants are fixed at creation.
CREATE TABLE mkt_experiment (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    key         text        NOT NULL UNIQUE CHECK (key ~ '^[a-z0-9][a-z0-9_-]{2,39}$'),
    name        text        NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
    campaign_id uuid        REFERENCES mkt_campaign (id),
    variants    jsonb       NOT NULL,
    min_sample  integer     NOT NULL DEFAULT 100 CHECK (min_sample BETWEEN 10 AND 1000000),
    status      text        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'running', 'stopped')),
    created_by  text        NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT current_timestamp,
    started_at  timestamptz,
    stopped_at  timestamptz
);

CREATE TABLE mkt_experiment_assignment (
    experiment_id uuid        NOT NULL REFERENCES mkt_experiment (id),
    subject       text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    variant       text        NOT NULL CHECK (variant ~ '^[a-z0-9][a-z0-9_-]{0,29}$'),
    assigned_at   timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (experiment_id, subject)
);

CREATE FUNCTION mkt_experiment_assignment_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'mkt_experiment_assignment is append-only' USING ERRCODE = '23000';
END $$;
CREATE TRIGGER mkt_experiment_assignment_append_only BEFORE UPDATE OR DELETE ON mkt_experiment_assignment
    FOR EACH ROW EXECUTE FUNCTION mkt_experiment_assignment_immutable();
