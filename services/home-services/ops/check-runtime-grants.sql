-- Check effective privileges from the migration account without exercising DDL or changing a live role.
SELECT set_config('zangar.runtime_role', :'runtime_role', false) \gset
DO $$
DECLARE
  app name := current_setting('zangar.runtime_role');
  role_attrs pg_roles%ROWTYPE;
  target regclass;
  privilege text;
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

  FOREACH target IN ARRAY ARRAY[
    'partner'::regclass, 'partner_member', 'service_offer', 'booking_request', 'specialist', 'estimate', 'estimate_line',
    'booking_photo', 'review', 'dispute', 'service_category', 'booking_event',
    'service_offer_image', 'offer_work', 'offer_specialist', 'offer_addon', 'offer_view_daily', 'order_stage', 'order_work_note'
  ] LOOP
    FOREACH privilege IN ARRAY ARRAY['SELECT', 'INSERT'] LOOP
      IF NOT has_table_privilege(app, target, privilege) THEN
        RAISE EXCEPTION 'runtime role lacks % on %', privilege, target;
      END IF;
    END LOOP;
    IF has_table_privilege(app, target, 'UPDATE') <> (target <> 'booking_event'::regclass) OR
       has_any_column_privilege(app, target, 'UPDATE') <> (target <> 'booking_event'::regclass) OR
       has_table_privilege(app, target, 'DELETE') <> (target IN ('estimate_line'::regclass, 'partner_member'::regclass, 'booking_photo'::regclass)) OR
       has_table_privilege(app, target, 'TRUNCATE,REFERENCES,TRIGGER') THEN
      -- DELETE exceptions: a revised proposed estimate replaces its own lines (V65); a company member can be removed (V96); a specialist removes a wrong work photo.
      RAISE EXCEPTION 'unexpected runtime table privileges on %', target;
    END IF;
  END LOOP;

  IF NOT has_table_privilege(app, 'business_application', 'SELECT') OR
     NOT has_table_privilege(app, 'business_application', 'INSERT') OR
     NOT has_table_privilege(app, 'business_application', 'UPDATE') OR
     has_table_privilege(app, 'business_application', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'business_application_event', 'SELECT') OR
     NOT has_table_privilege(app, 'business_application_event', 'INSERT') OR
     has_any_column_privilege(app, 'business_application_event', 'UPDATE') OR
     has_table_privilege(app, 'business_application_event', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on Business onboarding tables';
  END IF;

  IF NOT has_table_privilege(app, 'mkt_budget_limit', 'SELECT') OR NOT has_table_privilege(app, 'mkt_budget_limit', 'INSERT') OR
     NOT has_table_privilege(app, 'mkt_budget_limit', 'UPDATE') OR
     has_table_privilege(app, 'mkt_budget_limit', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'mkt_emergency_stop', 'UPDATE') OR
     has_table_privilege(app, 'mkt_emergency_stop', 'INSERT,DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on marketing budget tables';
  END IF;
  FOREACH target IN ARRAY ARRAY['mkt_ad_spend'::regclass, 'mkt_spend_confirmation', 'mkt_budget_journal'] LOOP
    IF NOT has_table_privilege(app, target, 'SELECT') OR NOT has_table_privilege(app, target, 'INSERT') OR
       has_any_column_privilege(app, target, 'UPDATE') OR has_table_privilege(app, target, 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'append-only marketing table % has unexpected runtime privileges', target;
    END IF;
  END LOOP;

  IF NOT has_table_privilege(app, 'user_address', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'user_address', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on user_address';
  END IF;

  IF NOT has_table_privilege(app, 'user_profile', 'SELECT') OR NOT has_table_privilege(app, 'user_profile', 'INSERT') OR
     NOT has_table_privilege(app, 'user_profile', 'UPDATE') OR NOT has_table_privilege(app, 'user_profile', 'DELETE') OR
     has_table_privilege(app, 'user_profile', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on user_profile';
  END IF;

  IF NOT has_table_privilege(app, 'user_avatar', 'SELECT') OR NOT has_table_privilege(app, 'user_avatar', 'INSERT') OR
     NOT has_table_privilege(app, 'user_avatar', 'UPDATE') OR NOT has_table_privilege(app, 'user_avatar', 'DELETE') OR
     has_table_privilege(app, 'user_avatar', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'account_deletion_request', 'SELECT') OR
     NOT has_table_privilege(app, 'account_deletion_request', 'INSERT') OR
     NOT has_table_privilege(app, 'account_deletion_request', 'UPDATE') OR
     has_table_privilege(app, 'account_deletion_request', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on account tables';
  END IF;

  IF NOT has_table_privilege(app, 'user_notification_state', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'user_notification_state', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on user_notification_state';
  END IF;

  IF NOT has_table_privilege(app, 'partner_schedule', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'partner_schedule', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on partner_schedule';
  END IF;

  IF NOT has_table_privilege(app, 'specialist_schedule', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'specialist_schedule', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on specialist_schedule';
  END IF;

  IF NOT has_table_privilege(app, 'booking_call_session', 'SELECT,INSERT') OR
     has_table_privilege(app, 'booking_call_session', 'UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on booking_call_session';
  END IF;

  IF NOT has_table_privilege(app, 'support_request', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'support_request', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on support_request';
  END IF;

  IF NOT has_table_privilege(app, 'control_support_note', 'SELECT') OR
     NOT has_table_privilege(app, 'control_support_note', 'INSERT') OR
     has_any_column_privilege(app, 'control_support_note', 'UPDATE') OR
     has_table_privilege(app, 'control_support_note', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on control_support_note';
  END IF;

  IF NOT has_table_privilege(app, 'city', 'SELECT') OR
     NOT has_table_privilege(app, 'city', 'INSERT') OR
     NOT has_table_privilege(app, 'city', 'UPDATE') OR
     has_table_privilege(app, 'city', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on city';
  END IF;

  IF NOT has_table_privilege(app, 'home_banner', 'SELECT') OR
     NOT has_table_privilege(app, 'home_banner', 'INSERT') OR
     NOT has_table_privilege(app, 'home_banner', 'UPDATE') OR
     has_table_privilege(app, 'home_banner', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on home_banner';
  END IF;

  IF NOT has_table_privilege(app, 'user_favorite', 'SELECT') OR
     NOT has_table_privilege(app, 'user_favorite', 'INSERT') OR
     NOT has_table_privilege(app, 'user_favorite', 'DELETE') OR
     has_table_privilege(app, 'user_favorite', 'UPDATE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on user_favorite';
  END IF;

  IF NOT has_table_privilege(app, 'order_photo', 'SELECT') OR NOT has_table_privilege(app, 'order_photo', 'INSERT') OR
     NOT has_table_privilege(app, 'order_photo', 'UPDATE') OR NOT has_table_privilege(app, 'order_photo', 'DELETE') OR
     has_table_privilege(app, 'order_photo', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'order_draft', 'SELECT') OR NOT has_table_privilege(app, 'order_draft', 'INSERT') OR
     NOT has_table_privilege(app, 'order_draft', 'UPDATE') OR NOT has_table_privilege(app, 'order_draft', 'DELETE') OR
     has_table_privilege(app, 'order_draft', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_sequence_privilege(app, 'order_number_seq', 'USAGE') OR
     has_sequence_privilege(app, 'order_number_seq', 'SELECT,UPDATE') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on checkout tables';
  END IF;

  IF NOT has_table_privilege(app, 'review_photo', 'SELECT') OR NOT has_table_privilege(app, 'review_photo', 'INSERT') OR
     NOT has_table_privilege(app, 'review_photo', 'UPDATE') OR NOT has_table_privilege(app, 'review_photo', 'DELETE') OR
     has_table_privilege(app, 'review_photo', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on review_photo';
  END IF;

  IF NOT has_table_privilege(app, 'payment_intent', 'SELECT') OR NOT has_table_privilege(app, 'payment_intent', 'INSERT') OR
     NOT has_table_privilege(app, 'payment_intent', 'UPDATE') OR
     has_table_privilege(app, 'payment_intent', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'payment_event', 'SELECT') OR NOT has_table_privilege(app, 'payment_event', 'INSERT') OR
     has_any_column_privilege(app, 'payment_event', 'UPDATE') OR
     has_table_privilege(app, 'payment_event', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'payment_method', 'SELECT') OR NOT has_table_privilege(app, 'payment_method', 'INSERT') OR
     NOT has_table_privilege(app, 'payment_method', 'UPDATE') OR NOT has_table_privilege(app, 'payment_method', 'DELETE') OR
     has_table_privilege(app, 'payment_method', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'payment_receipt', 'SELECT') OR NOT has_table_privilege(app, 'payment_receipt', 'INSERT') OR
     has_any_column_privilege(app, 'payment_receipt', 'UPDATE') OR
     has_table_privilege(app, 'payment_receipt', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'commission_rule', 'SELECT') OR NOT has_table_privilege(app, 'commission_rule', 'INSERT') OR
     has_any_column_privilege(app, 'commission_rule', 'UPDATE') OR
     has_table_privilege(app, 'commission_rule', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'payment_settlement', 'SELECT') OR NOT has_table_privilege(app, 'payment_settlement', 'INSERT') OR
     has_any_column_privilege(app, 'payment_settlement', 'UPDATE') OR
     has_table_privilege(app, 'payment_settlement', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
     RAISE EXCEPTION 'unexpected runtime privileges on payment tables';
  END IF;

  FOREACH target IN ARRAY ARRAY['partner_payment_method','payment_return','payment_collector','payment_settings_audit']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR has_table_privilege(app,target,'UPDATE') <> (target::text <> 'payment_settings_audit')
       OR has_table_privilege(app,target,'DELETE') <> (target::text = 'payment_collector')
       OR has_table_privilege(app,target,'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected direct payment privileges on %',target;
    END IF;
  END LOOP;

  IF NOT has_table_privilege(app, 'dispute_message', 'SELECT') OR NOT has_table_privilege(app, 'dispute_message', 'INSERT') OR
     has_any_column_privilege(app, 'dispute_message', 'UPDATE') OR
     has_table_privilege(app, 'dispute_message', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'support_message', 'SELECT') OR NOT has_table_privilege(app, 'support_message', 'INSERT') OR
     has_any_column_privilege(app, 'support_message', 'UPDATE') OR
     has_table_privilege(app, 'support_message', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'thread_photo', 'SELECT') OR NOT has_table_privilege(app, 'thread_photo', 'INSERT') OR
     NOT has_table_privilege(app, 'thread_photo', 'UPDATE') OR NOT has_table_privilege(app, 'thread_photo', 'DELETE') OR
     has_table_privilege(app, 'thread_photo', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on thread tables';
  END IF;

  FOREACH target IN ARRAY ARRAY['mkt_audience_consent','mkt_audience_delivery_pref','mkt_audience_member']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR NOT has_table_privilege(app,target,'UPDATE') OR NOT has_table_privilege(app,target,'DELETE')
       OR has_table_privilege(app,target,'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected marketing audience privileges on %',target;
    END IF;
  END LOOP;

  FOREACH target IN ARRAY ARRAY['notification_device','notification_outbox','notification_preference','notification_cursor','notification_seen']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR has_table_privilege(app,target,'UPDATE') <> (target::text <> 'notification_seen')
       OR has_table_privilege(app,target,'DELETE') <> (target::text IN ('notification_device','notification_outbox'))
       OR has_table_privilege(app,target,'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected notification privileges on %',target;
    END IF;
  END LOOP;

  IF NOT has_table_privilege(app, 'control_order_policy', 'SELECT') OR NOT has_table_privilege(app, 'control_order_policy', 'UPDATE') OR
     has_table_privilege(app, 'control_order_policy', 'INSERT,DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on control_order_policy';
  END IF;

  FOREACH target IN ARRAY ARRAY['mkt_partner_lead','mkt_competitor','mkt_market_observation','mkt_partner_stage_event','mkt_partner_contact_event']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR has_any_column_privilege(app,target,'UPDATE') <> (target::text NOT IN ('mkt_partner_stage_event','mkt_partner_contact_event'))
       -- Lead retention (V116) may delete a lead with its history; the history triggers refuse every other delete.
       OR has_table_privilege(app,target,'DELETE') <> (target::text NOT IN ('mkt_competitor','mkt_market_observation'))
       OR has_table_privilege(app,target,'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected partner CRM privileges on %',target;
    END IF;
  END LOOP;

  FOREACH target IN ARRAY ARRAY['mkt_content_item','mkt_ai_agent_task','mkt_content_version','mkt_content_event']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR has_any_column_privilege(app,target,'UPDATE') <> (target IN ('mkt_content_item'::regclass, 'mkt_ai_agent_task'::regclass))
       OR has_table_privilege(app,target,'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected marketing content privileges on %',target;
    END IF;
  END LOOP;

  FOREACH target IN ARRAY ARRAY['account_restriction','restriction_appeal']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR NOT has_table_privilege(app,target,'UPDATE') OR has_table_privilege(app,target,'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected restriction privileges on %',target;
    END IF;
  END LOOP;

  FOREACH target IN ARRAY ARRAY['legal_acceptance','account_data_export']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR NOT has_table_privilege(app,target,'DELETE') OR has_any_column_privilege(app,target,'UPDATE')
       OR has_table_privilege(app,target,'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected privacy privileges on %',target;
    END IF;
  END LOOP;

  IF has_any_column_privilege(app, 'flyway_schema_history', 'SELECT,INSERT,UPDATE,REFERENCES') OR
     has_table_privilege(app, 'flyway_schema_history', 'DELETE,TRUNCATE,TRIGGER') OR
     NOT has_sequence_privilege(app, 'booking_event_id_seq', 'USAGE') OR
     has_sequence_privilege(app, 'booking_event_id_seq', 'SELECT,UPDATE') THEN
    RAISE EXCEPTION 'unexpected runtime Flyway or audit sequence privileges';
  END IF;

  FOREACH target IN ARRAY ARRAY['security_event','security_incident_event','risk_rule','risk_signal','fraud_case_event',
                                'security_incident','fraud_case',
                                'security_policy_version','security_policy_decision']::regclass[] LOOP
    IF NOT has_table_privilege(app,target,'SELECT') OR NOT has_table_privilege(app,target,'INSERT')
       OR has_any_column_privilege(app,target,'UPDATE') <> (target IN ('security_incident'::regclass, 'fraud_case'::regclass))
       OR has_table_privilege(app,target,'DELETE')
          <> (target IN ('risk_signal'::regclass, 'fraud_case'::regclass, 'fraud_case_event'::regclass))
       OR has_table_privilege(app,target,'TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected security privileges on %',target;
    END IF;
  END LOOP;

  IF NOT has_table_privilege(app, 'global_outbox', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_outbox', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_aggregate_version', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'global_aggregate_version', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_projection', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_projection', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_cursor', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_cursor', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_restriction', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_restriction', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_erasure', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_erasure', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_city', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_city', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_company', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_company', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_backfill', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_backfill', 'TRUNCATE,REFERENCES,TRIGGER') OR
     NOT has_table_privilege(app, 'global_reconciliation', 'SELECT,INSERT,UPDATE,DELETE') OR
     has_table_privilege(app, 'global_reconciliation', 'TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on global channel tables';
  END IF;

  IF NOT has_function_privilege(app, 'partition_ensure_months(text, integer)', 'EXECUTE') OR
     NOT has_function_privilege(app, 'partition_status()', 'EXECUTE') OR
     NOT has_function_privilege(app, 'partition_drop_expired(text, integer)', 'EXECUTE') OR
     EXISTS (SELECT 1 FROM pg_proc p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
             WHERE p.pronamespace = 'public'::regnamespace AND p.proname LIKE 'partition\_%' AND a.grantee = 0) OR
     EXISTS (SELECT 1 FROM pg_inherits i, pg_class c WHERE c.oid = i.inhrelid AND c.relnamespace = 'public'::regnamespace
             AND c.relkind = 'r' AND has_table_privilege(app, c.oid, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')) THEN
    RAISE EXCEPTION 'unexpected runtime privileges on partitions or partition functions';
  END IF;
END
$$;
