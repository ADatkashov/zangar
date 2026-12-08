-- Team management and the partner's work schedule. Expand-only.
-- available: the partner's own switch ("on shift"); an unavailable specialist cannot be assigned new jobs (active = still employed).
ALTER TABLE specialist ADD COLUMN available boolean NOT NULL DEFAULT true;

-- Working days of a partner. No rows = no schedule configured = every day, within each offer's own hours (the behaviour before this
-- migration). With rows, only the listed weekdays (1 = Monday .. 7 = Sunday, Asia/Almaty) are bookable, inside [start_time, end_time].
CREATE TABLE partner_schedule (
    partner_id uuid     NOT NULL REFERENCES partner (id),
    weekday    smallint NOT NULL CHECK (weekday BETWEEN 1 AND 7),
    start_time time     NOT NULL,
    end_time   time     NOT NULL,
    PRIMARY KEY (partner_id, weekday),
    CHECK (end_time > start_time)
);
