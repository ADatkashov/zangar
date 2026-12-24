-- Control order settings (slot 110): one seeded row, changed by UPDATE only. Defaults keep the behaviour that was
-- hardcoded before (30 minute decision window, no minimum lead time).
CREATE TABLE control_order_policy (
    id                      smallint    PRIMARY KEY CHECK (id = 1),
    decision_window_minutes integer     NOT NULL CHECK (decision_window_minutes BETWEEN 15 AND 240),
    min_lead_minutes        integer     NOT NULL CHECK (min_lead_minutes BETWEEN 0 AND 2880),
    version                 integer     NOT NULL DEFAULT 0,
    updated_at              timestamptz NOT NULL DEFAULT clock_timestamp(),
    updated_by              text        CHECK (length(updated_by) <= 128)
);
INSERT INTO control_order_policy (id, decision_window_minutes, min_lead_minutes) VALUES (1, 30, 0);
