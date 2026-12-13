-- Per-specialist weekly working hours (B10). No rows means no personal restriction (the company
-- schedule and the specialist's on-shift switch still apply); rows narrow only assignment, never
-- the consumer-visible slot grid, which stays governed by offer hours + partner_schedule.
CREATE TABLE specialist_schedule (
    specialist_id uuid NOT NULL REFERENCES specialist (id),
    weekday       smallint NOT NULL CHECK (weekday BETWEEN 1 AND 7),
    start_time    time NOT NULL,
    end_time      time NOT NULL CHECK (end_time > start_time),
    PRIMARY KEY (specialist_id, weekday)
);
