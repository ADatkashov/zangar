-- A Control block of a client (ADR-017, as in Home Services): the blocked client starts nothing new in Beauty.
-- Global to the client, so it lives on the primary shard and does not move with a city.
CREATE TABLE control_client_block (
    subject    text PRIMARY KEY CHECK (btrim(subject) <> '' AND char_length(subject) <= 128),
    reason     text        NOT NULL CHECK (btrim(reason) <> '' AND char_length(reason) <= 500),
    blocked_by text        NOT NULL CHECK (btrim(blocked_by) <> ''),
    blocked_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX control_client_block_recent ON control_client_block (blocked_at DESC, subject);

ALTER TABLE control_audit_log DROP CONSTRAINT control_audit_log_target_type_check;
ALTER TABLE control_audit_log ADD CONSTRAINT control_audit_log_target_type_check
    CHECK (target_type IN ('operator', 'partner', 'specialist', 'service', 'review', 'client'));

CREATE OR REPLACE FUNCTION beauty_erase_subject(p_subject text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    DELETE FROM notification_device WHERE subject = p_subject;
    DELETE FROM notification_preference WHERE subject = p_subject;
    DELETE FROM user_notification_state WHERE subject = p_subject;
    DELETE FROM specialist_invite_failure WHERE subject = p_subject;
    DELETE FROM beauty_promo_failure WHERE subject = p_subject;
    DELETE FROM consumer_favorite_salon WHERE consumer_subject = p_subject AND city_open(city_id);
    UPDATE appointment_request SET client_name = NULL, client_phone_masked = NULL, client_contact_source = NULL
        WHERE consumer_subject = p_subject AND client_contact_source IS NOT NULL AND city_erasable(city_id);
    DELETE FROM pro_role_grant WHERE subject = p_subject AND city_open(city_id);
    UPDATE specialist SET subject = NULL, updated_at = current_timestamp
        WHERE subject = p_subject AND city_open(city_id);
    DELETE FROM partner_member WHERE subject = p_subject AND city_open(city_id);
    DELETE FROM control_operator WHERE subject = p_subject;
    -- The block stays in force without its note.
    UPDATE control_client_block SET reason = 'erased' WHERE subject = p_subject;
    DELETE FROM global_push_restriction WHERE subject = p_subject;
    DELETE FROM global_aggregate_version WHERE aggregate_type = 'operator' AND aggregate_id = p_subject;
END $$;
REVOKE ALL ON FUNCTION beauty_erase_subject(text) FROM PUBLIC;

ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_client_block;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM public.city_move_catalog_before_client_block()
    UNION ALL
    SELECT 'control_client_block', 'global', NULL::text, NULL::text, NULL::text
$$;
