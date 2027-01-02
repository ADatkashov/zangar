-- An operator decides a dispute on an order in progress. Expand-only.
-- The amount an operator sets is an estimate without a proposing specialist.
ALTER TABLE estimate ALTER COLUMN proposed_by DROP NOT NULL;
-- Who opened the dispute: the customer (all existing rows) or the company.
ALTER TABLE dispute ADD COLUMN opened_by text NOT NULL DEFAULT 'consumer' CHECK (opened_by IN ('consumer','business'));
