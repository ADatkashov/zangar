-- The specialist joins dispute and support threads as a participant (ZANGAR Pro MVP): widen the author_role
-- checks from ('consumer','control') to include 'pro'. Deciding a dispute stays with Control; the pro only
-- reads the thread of disputes on their own jobs and posts messages. Expand-only constraint widening.

ALTER TABLE dispute_message DROP CONSTRAINT IF EXISTS dispute_message_author_role_check;
ALTER TABLE dispute_message ADD CONSTRAINT dispute_message_author_role_check CHECK (author_role IN ('consumer', 'control', 'pro'));

ALTER TABLE support_message DROP CONSTRAINT IF EXISTS support_message_author_role_check;
ALTER TABLE support_message ADD CONSTRAINT support_message_author_role_check CHECK (author_role IN ('consumer', 'control', 'pro'));
