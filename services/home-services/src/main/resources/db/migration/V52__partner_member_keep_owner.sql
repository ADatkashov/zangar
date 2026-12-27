-- ADR 015 step 3: a business never loses its last OWNER through a role change.
CREATE FUNCTION partner_member_keep_owner() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.role = 'OWNER' AND NEW.role <> 'OWNER'
       AND NOT EXISTS (SELECT 1 FROM partner_member
                       WHERE partner_id = OLD.partner_id AND role = 'OWNER' AND subject <> OLD.subject) THEN
        RAISE EXCEPTION 'last_owner' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER partner_member_keep_owner BEFORE UPDATE OF role ON partner_member
    FOR EACH ROW EXECUTE FUNCTION partner_member_keep_owner();
