-- Check effective privileges from the migration account without exercising DDL or changing a live role.
SELECT set_config('zangar.runtime_role', :'runtime_role', false) \gset
DO $$
DECLARE
  app name := current_setting('zangar.runtime_role');
  role_attrs pg_roles%ROWTYPE;
  target regclass;
BEGIN
  SELECT * INTO STRICT role_attrs FROM pg_roles WHERE rolname = app;
  IF NOT role_attrs.rolcanlogin OR role_attrs.rolsuper OR role_attrs.rolcreatedb OR role_attrs.rolcreaterole
     OR role_attrs.rolreplication OR role_attrs.rolbypassrls OR role_attrs.rolinherit
     OR EXISTS (SELECT 1 FROM pg_auth_members WHERE member = role_attrs.oid) THEN
    RAISE EXCEPTION 'unexpected runtime role attributes or memberships';
  END IF;
  IF NOT has_database_privilege(app, current_database(), 'CONNECT') OR
     has_database_privilege(app, current_database(), 'CREATE,TEMP') OR
     NOT has_schema_privilege(app, 'public', 'USAGE') OR has_schema_privilege(app, 'public', 'CREATE') THEN
    RAISE EXCEPTION 'unexpected runtime database or schema privileges';
  END IF;

  FOREACH target IN ARRAY ARRAY['partner'::regclass, 'partner_member', 'specialist', 'service_offer'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT,INSERT,UPDATE') OR
       has_table_privilege(app, target, 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on %', target;
    END IF;
  END LOOP;

  IF NOT has_table_privilege(app, 'partner_schedule', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'partner_schedule', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on partner_schedule';
  END IF;

  IF NOT has_table_privilege(app, 'service_category', 'SELECT') OR
     has_table_privilege(app, 'service_category', 'INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on service_category';
  END IF;

  IF NOT has_table_privilege(app, 'appointment_request', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'appointment_request', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'appointment_event', 'SELECT,INSERT') OR
     has_any_column_privilege(app, 'appointment_event', 'UPDATE') OR
     has_table_privilege(app, 'appointment_event', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'specialist_time_off', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'specialist_time_off', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_sequence_privilege(app, 'appointment_number_seq', 'USAGE') OR
     NOT has_sequence_privilege(app, 'appointment_event_id_seq', 'USAGE') OR
     has_sequence_privilege(app, 'appointment_event_id_seq', 'SELECT,UPDATE') OR
     has_sequence_privilege(app, 'appointment_number_seq', 'SELECT,UPDATE') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on appointment tables';
  END IF;

  IF NOT has_table_privilege(app, 'completion_confirmation', 'SELECT,INSERT') OR
     has_any_column_privilege(app, 'completion_confirmation', 'UPDATE') OR
     has_table_privilege(app, 'completion_confirmation', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'review', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'review', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on completion/review tables';
  END IF;

  IF NOT has_table_privilege(app, 'user_notification_state', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'user_notification_state', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on user_notification_state';
  END IF;

  IF NOT has_table_privilege(app, 'notification_device', 'SELECT,INSERT,UPDATE,DELETE') OR
     NOT has_table_privilege(app, 'notification_outbox', 'SELECT,INSERT,UPDATE,DELETE') OR
     NOT has_table_privilege(app, 'notification_preference', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'notification_preference', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     has_table_privilege(app, 'notification_device', 'TRUNCATE,REFERENCES,TRIGGER') OR
     has_table_privilege(app, 'notification_outbox', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on push notification tables';
  END IF;

  IF NOT has_table_privilege(app, 'service_offer_image', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'service_offer_image', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on service_offer_image';
  END IF;

  IF NOT has_table_privilege(app, 'appointment_item', 'SELECT,INSERT') OR
     has_any_column_privilege(app, 'appointment_item', 'UPDATE') OR
     has_table_privilege(app, 'appointment_item', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'consumer_favorite_salon', 'SELECT,INSERT,DELETE') OR
     has_any_column_privilege(app, 'consumer_favorite_salon', 'UPDATE') OR
     has_table_privilege(app, 'consumer_favorite_salon', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'appointment_payment', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'appointment_payment', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'appointment_payment_event', 'SELECT,INSERT') OR
     has_any_column_privilege(app, 'appointment_payment_event', 'UPDATE') OR
     has_table_privilege(app, 'appointment_payment_event', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_sequence_privilege(app, 'appointment_payment_event_id_seq', 'USAGE') OR
     has_sequence_privilege(app, 'appointment_payment_event_id_seq', 'SELECT,UPDATE') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on client v2 tables';
  END IF;

  IF NOT has_table_privilege(app, 'specialist_invite', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'specialist_invite', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on specialist_invite';
  END IF;

  IF NOT has_table_privilege(app, 'pro_role_grant', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'pro_role_grant', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on pro_role_grant';
  END IF;

  FOREACH target IN ARRAY ARRAY['specialist_account_event'::regclass, 'specialist_invite_failure'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT,INSERT') OR
       has_any_column_privilege(app, target, 'UPDATE') OR
       has_table_privilege(app, target, 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on %', target;
    END IF;
  END LOOP;

  IF NOT has_sequence_privilege(app, 'specialist_account_event_id_seq', 'USAGE') OR
     has_sequence_privilege(app, 'specialist_account_event_id_seq', 'SELECT,UPDATE') OR
     NOT has_sequence_privilege(app, 'specialist_invite_failure_id_seq', 'USAGE') OR
     has_sequence_privilege(app, 'specialist_invite_failure_id_seq', 'SELECT,UPDATE') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on specialist history sequences';
  END IF;

  IF NOT has_table_privilege(app, 'control_client_block', 'SELECT,INSERT,DELETE') OR
     has_table_privilege(app, 'control_client_block', 'UPDATE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'control_operator', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'control_operator', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'control_audit_log', 'SELECT,INSERT') OR
     has_any_column_privilege(app, 'control_audit_log', 'UPDATE') OR
     has_table_privilege(app, 'control_audit_log', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_sequence_privilege(app, 'control_audit_log_id_seq', 'USAGE') OR
     has_sequence_privilege(app, 'control_audit_log_id_seq', 'SELECT,UPDATE') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on control tables';
  END IF;

  IF has_any_column_privilege(app, 'flyway_schema_history', 'SELECT,INSERT,UPDATE,REFERENCES') OR
     has_table_privilege(app, 'flyway_schema_history', 'DELETE,TRUNCATE,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime Flyway history privileges';
  END IF;

  IF NOT has_function_privilege(app, 'partition_ensure_months(text, integer)', 'EXECUTE') OR
     NOT has_function_privilege(app, 'partition_status()', 'EXECUTE') OR
     EXISTS (SELECT 1 FROM pg_proc p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
             WHERE p.pronamespace = 'public'::regnamespace AND p.proname LIKE 'partition\_%' AND a.grantee = 0) OR
     EXISTS (SELECT 1 FROM pg_inherits i, pg_class c WHERE c.oid = i.inhrelid AND c.relnamespace = 'public'::regnamespace
             AND c.relkind = 'r' AND has_table_privilege(app, c.oid, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')) THEN
    RAISE EXCEPTION 'unexpected runtime privileges on partitions or partition functions';
  END IF;
END
$$;
DO $$
DECLARE
  app name := current_setting('zangar.runtime_role');
  target regclass;
BEGIN
  FOREACH target IN ARRAY ARRAY['specialist_schedule'::regclass, 'specialist_break', 'specialist_service'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT,INSERT,UPDATE,DELETE') OR
       has_table_privilege(app, target, 'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on %', target;
    END IF;
  END LOOP;
END
$$;
DO $$
DECLARE
  app name := current_setting('zangar.runtime_role');
  target regclass;
BEGIN
  FOREACH target IN ARRAY ARRAY['beauty_promo_code'::regclass, 'beauty_promo_redemption'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT,INSERT,UPDATE') OR
       has_table_privilege(app, target, 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on %', target;
    END IF;
  END LOOP;
  FOREACH target IN ARRAY ARRAY['beauty_promo_ledger'::regclass, 'beauty_promo_failure'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT,INSERT') OR
       has_any_column_privilege(app, target, 'UPDATE') OR
       has_table_privilege(app, target, 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on %', target;
    END IF;
  END LOOP;
END
$$;
DO $$
DECLARE
  app name := current_setting('zangar.runtime_role');
  target regclass;
BEGIN
  IF to_regclass('public.global_outbox') IS NULL THEN
    RETURN;
  END IF;
  FOREACH target IN ARRAY ARRAY['global_outbox'::regclass, 'global_projection', 'global_city',
      'global_push_restriction', 'global_device_suppression', 'global_erasure'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT,INSERT,UPDATE,DELETE') OR
       has_table_privilege(app, target, 'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on %', target;
    END IF;
  END LOOP;
  FOREACH target IN ARRAY ARRAY['global_aggregate_version'::regclass, 'global_cursor', 'global_sync_state',
      'global_backfill', 'global_erasure_log'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT,INSERT,UPDATE') OR
       has_table_privilege(app, target, 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on %', target;
    END IF;
  END LOOP;
  IF NOT has_function_privilege(app, 'beauty_erase_subject(text)', 'EXECUTE') OR
     EXISTS (SELECT 1 FROM pg_proc p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
             WHERE p.pronamespace = 'public'::regnamespace AND p.proname = 'beauty_erase_subject' AND a.grantee = 0) THEN
    RAISE EXCEPTION 'unexpected runtime privileges on the erasure function';
  END IF;
END
$$;
