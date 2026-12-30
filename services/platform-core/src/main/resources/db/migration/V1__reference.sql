-- Reference aggregate of the channel (ADR-025). A null label marks an erased item. No personal data.
CREATE TABLE reference_item (
    item_id    text        PRIMARY KEY,
    label      text        CHECK (length(label) <= 200),
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);
