-- ADR 015 step 6: a member account may be linked to one specialist of the same business.
-- STAFF then sees only the bookings assigned to that specialist; unlinked STAFF see none.
ALTER TABLE partner_member ADD COLUMN specialist_id uuid REFERENCES specialist (id);
CREATE UNIQUE INDEX partner_member_specialist_uq ON partner_member (specialist_id) WHERE specialist_id IS NOT NULL;

ALTER TABLE partner_member_audit DROP CONSTRAINT partner_member_audit_action_check;
ALTER TABLE partner_member_audit ADD CONSTRAINT partner_member_audit_action_check
    CHECK (action IN ('ROLE_CHANGED', 'INVITE_CREATED', 'INVITE_REVOKED', 'INVITE_ACCEPTED', 'SPECIALIST_LINKED', 'SPECIALIST_UNLINKED'));
