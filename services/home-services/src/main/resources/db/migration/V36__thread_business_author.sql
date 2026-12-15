-- The business (partner) joins dispute threads as a participant (Business MVP, ref 32): widen the
-- dispute_message author_role check to include 'business'. Deciding a dispute stays with Control; the
-- business only reads/posts on disputes of its own bookings. Expand-only constraint widening.

ALTER TABLE dispute_message DROP CONSTRAINT IF EXISTS dispute_message_author_role_check;
ALTER TABLE dispute_message ADD CONSTRAINT dispute_message_author_role_check CHECK (author_role IN ('consumer', 'control', 'pro', 'business'));
