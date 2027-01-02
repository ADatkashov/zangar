-- STEP 3 of the DB order: explicit grants for the runtime role (never default privileges).
-- Run by the migration owner AFTER Flyway succeeded. Replace :runtime_role with beauty_app.
GRANT USAGE ON SCHEMA public TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON partner, partner_member, specialist, service_offer TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON partner_schedule TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON specialist_invite TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON pro_role_grant TO :runtime_role;
GRANT SELECT, INSERT ON specialist_account_event, specialist_invite_failure TO :runtime_role;
GRANT USAGE ON SEQUENCE specialist_account_event_id_seq, specialist_invite_failure_id_seq TO :runtime_role;
GRANT SELECT ON service_category TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON appointment_request TO :runtime_role;
GRANT SELECT, INSERT ON appointment_event TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON specialist_time_off TO :runtime_role;
GRANT USAGE ON SEQUENCE appointment_number_seq TO :runtime_role;
-- The id sequence of appointment_event (bigserial): without it the runtime role cannot record any appointment event.
GRANT USAGE ON SEQUENCE appointment_event_id_seq TO :runtime_role;
GRANT SELECT, INSERT ON completion_confirmation TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON review TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON user_notification_state TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON service_offer_image TO :runtime_role;
REVOKE ALL ON flyway_schema_history FROM :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON notification_device, notification_outbox TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON notification_preference TO :runtime_role;
GRANT SELECT, INSERT ON appointment_item TO :runtime_role;
GRANT SELECT, INSERT, DELETE ON consumer_favorite_salon TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON appointment_payment TO :runtime_role;
GRANT SELECT, INSERT ON appointment_payment_event TO :runtime_role;
GRANT USAGE ON SEQUENCE appointment_payment_event_id_seq TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON control_operator TO :runtime_role;
GRANT SELECT, INSERT ON control_audit_log TO :runtime_role;
GRANT USAGE ON SEQUENCE control_audit_log_id_seq TO :runtime_role;
-- Partition maintenance (history tables are partitioned by month): the runtime role has no DDL; these SECURITY DEFINER
-- functions only add future partitions of an allowlist and report coverage. Grants on the parent tables cover partitions.
GRANT EXECUTE ON FUNCTION partition_ensure_months(text, integer) TO :runtime_role;
GRANT EXECUTE ON FUNCTION partition_status() TO :runtime_role;
-- V21: specialists' own weekly hours and breaks are replaced as a whole. Skipped on a schema that predates them; the
-- role name goes through a setting because psql does not substitute variables inside a DO body.
SET zangar.grant_role = :runtime_role;
DO $$
BEGIN
  IF to_regclass('public.specialist_schedule') IS NOT NULL THEN
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON specialist_schedule, specialist_break TO %I',
                   current_setting('zangar.grant_role'));
  END IF;
END
$$;
-- V26: which specialists perform a service; the list of one service is replaced as a whole.
DO $$
BEGIN
  IF to_regclass('public.specialist_service') IS NOT NULL THEN
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON specialist_service TO %I',
                   current_setting('zangar.grant_role'));
  END IF;
END
$$;
-- V25: salon promo codes. Skipped on a schema that predates them. The money register is insert-and-read only.
DO $$
BEGIN
  IF to_regclass('public.beauty_promo_code') IS NOT NULL THEN
    EXECUTE format('GRANT SELECT, INSERT, UPDATE ON beauty_promo_code, beauty_promo_redemption TO %I',
                   current_setting('zangar.grant_role'));
    EXECUTE format('GRANT SELECT, INSERT ON beauty_promo_ledger, beauty_promo_failure TO %I',
                   current_setting('zangar.grant_role'));
    EXECUTE format('GRANT USAGE ON SEQUENCE beauty_promo_ledger_id_seq, beauty_promo_failure_id_seq TO %I',
                   current_setting('zangar.grant_role'));
  END IF;
END
$$;
-- V40: global data channel (ADR-025). Skipped on a schema that predates it.
DO $$
BEGIN
  IF to_regclass('public.global_outbox') IS NOT NULL THEN
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON global_outbox, global_projection, global_city, '
                   'global_push_restriction, global_device_suppression, global_erasure TO %I',
                   current_setting('zangar.grant_role'));
    EXECUTE format('GRANT SELECT, INSERT, UPDATE ON global_aggregate_version, global_cursor, global_sync_state, '
                   'global_backfill, global_erasure_log TO %I', current_setting('zangar.grant_role'));
    EXECUTE format('GRANT EXECUTE ON FUNCTION beauty_erase_subject(text) TO %I', current_setting('zangar.grant_role'));
  END IF;
END
$$;
-- V42: client block. Skipped on a schema that predates it.
DO $$
BEGIN
  IF to_regclass('public.control_client_block') IS NOT NULL THEN
    EXECUTE format('GRANT SELECT, INSERT, DELETE ON control_client_block TO %I', current_setting('zangar.grant_role'));
  END IF;
END
$$;
