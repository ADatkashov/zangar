-- Internal operator notes on a support request (slot 073, ref 030). Append-only and never exposed to customers or partners.
CREATE TABLE control_support_note (
    id uuid PRIMARY KEY,
    support_request_id uuid NOT NULL REFERENCES support_request(id),
    author_subject varchar(128) NOT NULL,
    author_name varchar(80) NOT NULL,
    body varchar(1000) NOT NULL CHECK (btrim(body) <> ''),
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX control_support_note_request_idx ON control_support_note (support_request_id, created_at, id);
