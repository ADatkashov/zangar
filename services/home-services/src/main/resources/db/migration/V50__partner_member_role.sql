-- ADR 015: role of a member inside a business. Every existing member keeps today's full access (OWNER).
ALTER TABLE partner_member
    ADD COLUMN role text NOT NULL DEFAULT 'OWNER'
        CONSTRAINT partner_member_role_check CHECK (role IN ('OWNER', 'MANAGER', 'STAFF', 'VIEWER'));
