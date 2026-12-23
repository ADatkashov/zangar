-- Control support: priority, assignment and SLA targets (slots 074, 075). Expand-only. The first response time of a request is
-- its existing replied_at; the target comes from the priority policy below. Assignment is a single operator at a time.
ALTER TABLE support_request
    ADD COLUMN priority         text        NOT NULL DEFAULT 'medium' CHECK (priority IN ('high', 'medium', 'low')),
    ADD COLUMN assignee_subject text        CHECK (assignee_subject IS NULL OR btrim(assignee_subject) <> ''),
    ADD COLUMN assignee_name    text        CHECK (assignee_name IS NULL OR char_length(btrim(assignee_name)) BETWEEN 1 AND 80),
    ADD COLUMN assigned_at      timestamptz,
    ADD CONSTRAINT support_assignment_complete CHECK ((assignee_subject IS NULL) = (assigned_at IS NULL));
CREATE INDEX ix_support_request_assignee ON support_request (assignee_subject, created_at DESC) WHERE assignee_subject IS NOT NULL;

CREATE TABLE support_sla_policy (
    priority               text PRIMARY KEY CHECK (priority IN ('high', 'medium', 'low')),
    first_response_minutes integer NOT NULL CHECK (first_response_minutes BETWEEN 1 AND 10080)
);
INSERT INTO support_sla_policy (priority, first_response_minutes) VALUES ('high', 60), ('medium', 240), ('low', 1440);
