-- Estimate line items (expand-only: a new table). The specialist breaks a proposed price into work/material
-- positions with quantity, unit and unit price; the estimate total must equal the sum of the lines.
-- Integer tenge throughout: line_total_tenge = qty * unit_price_tenge, checked with bigint arithmetic.

CREATE TABLE estimate_line (
    id               uuid PRIMARY KEY,
    estimate_id      uuid        NOT NULL REFERENCES estimate (id),
    position         integer     NOT NULL CHECK (position BETWEEN 1 AND 50),
    kind             text        NOT NULL CHECK (kind IN ('service', 'material')),
    title            text        NOT NULL CHECK (length(title) BETWEEN 1 AND 120),
    qty              integer     NOT NULL CHECK (qty BETWEEN 1 AND 100000),
    unit             text        NOT NULL DEFAULT 'шт' CHECK (length(unit) BETWEEN 1 AND 20),
    unit_price_tenge integer     NOT NULL CHECK (unit_price_tenge BETWEEN 1 AND 10000000),
    line_total_tenge integer     NOT NULL CHECK (line_total_tenge BETWEEN 1 AND 10000000
                                                 AND line_total_tenge = qty::bigint * unit_price_tenge),
    UNIQUE (estimate_id, position)
);
CREATE INDEX idx_estimate_line_estimate ON estimate_line (estimate_id, position);
