-- Stage 7 of ADR-024: what a city move between shards needs from this schema (docs/database/CITY_MOVE_RUNBOOK.md).
-- Adds functions and triggers only: no table, column or row changes. In a database that is not a shard (no
-- route_fence) every check passes, so the running application behaves as before.
SET LOCAL lock_timeout = '10s';

-- Every table is classified; a move refuses a schema with a table missing from this list.
-- city: moves with its city_id (via_table/via_column: the city comes from that parent). reference: copied to the other
-- shard, never owned by a city. global: stays where it is. local: per-shard infrastructure.
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        ('city', 'reference', NULL::text, NULL::text, NULL::text),
        ('service_category', 'reference', NULL, NULL, NULL),
        ('partner', 'reference', NULL, NULL, NULL),
        ('partner_member_invite', 'reference', NULL, NULL, NULL),
        ('partner_member', 'reference', NULL, NULL, NULL),
        ('partner_schedule', 'reference', NULL, NULL, NULL),
        ('partner_payment_method', 'reference', NULL, NULL, NULL),
        ('commission_rule', 'reference', NULL, NULL, NULL),
        ('control_order_policy', 'reference', NULL, NULL, NULL),
        ('home_banner', 'reference', NULL, NULL, NULL),
        ('home_collection', 'reference', NULL, NULL, NULL),
        ('home_section', 'reference', NULL, NULL, '{city,section_key}'),
        ('platform_maintenance', 'reference', NULL, NULL, NULL),
        ('vertical', 'reference', NULL, NULL, NULL),
        ('vertical_city', 'reference', NULL, NULL, NULL),
        ('geo_district', 'city', NULL, NULL, NULL),
        ('geo_zone', 'city', NULL, NULL, NULL),
        ('service_offer', 'city', NULL, NULL, NULL),
        ('geo_zone_district', 'city', NULL, NULL, NULL),
        ('geo_zone_category', 'city', NULL, NULL, NULL),
        ('service_offer_attribute', 'city', NULL, NULL, NULL),
        ('service_offer_image', 'city', NULL, NULL, NULL),
        ('offer_addon', 'city', NULL, NULL, NULL),
        ('offer_work', 'city', NULL, NULL, NULL),
        ('offer_view_daily', 'city', NULL, NULL, NULL),
        ('offer_specialist', 'city', NULL, NULL, NULL),
        ('order_draft', 'city', NULL, NULL, NULL),
        ('home_collection_item', 'city', NULL, NULL, NULL),
        ('home_special_offer', 'city', NULL, NULL, NULL),
        ('user_favorite', 'city', NULL, NULL, NULL),
        ('user_service_view', 'city', NULL, NULL, NULL),
        ('specialist', 'city', NULL, NULL, NULL),
        ('specialist_schedule', 'city', NULL, NULL, NULL),
        ('specialist_document', 'city', NULL, NULL, NULL),
        ('specialist_connection_request', 'city', NULL, NULL, NULL),
        ('payment_collector', 'city', NULL, NULL, NULL),
        ('user_favorite_master', 'city', NULL, NULL, NULL),
        ('booking_request', 'city', NULL, NULL, NULL),
        ('booking_event', 'city', NULL, NULL, NULL),
        ('booking_photo', 'city', NULL, NULL, NULL),
        ('booking_call_session', 'city', NULL, NULL, NULL),
        ('booking_control_note', 'city', NULL, NULL, NULL),
        ('completion_confirmation', 'city', NULL, NULL, NULL),
        ('control_order_action', 'city', NULL, NULL, NULL),
        ('dispute', 'city', NULL, NULL, NULL),
        ('estimate', 'city', NULL, NULL, NULL),
        ('order_chat_message', 'city', NULL, NULL, NULL),
        ('order_chat_receipt', 'city', NULL, NULL, NULL),
        ('order_photo', 'city', NULL, NULL, NULL),
        ('order_stage', 'city', NULL, NULL, NULL),
        ('order_work_note', 'city', NULL, NULL, NULL),
        ('review', 'city', NULL, NULL, NULL),
        ('specialist_location', 'city', NULL, NULL, NULL),
        ('notification_outbox', 'city', NULL, NULL, NULL),
        ('realtime_event', 'city', NULL, NULL, NULL),
        ('control_dispute_decision', 'city', NULL, NULL, NULL),
        ('dispute_message', 'city', NULL, NULL, NULL),
        ('estimate_line', 'city', NULL, NULL, NULL),
        ('notification_seen', 'city', NULL, NULL, NULL),
        ('review_complaint', 'city', NULL, NULL, NULL),
        ('review_moderation_event', 'city', NULL, NULL, NULL),
        ('review_photo', 'city', NULL, NULL, NULL),
        ('review_reply', 'city', NULL, NULL, NULL),
        ('payment_intent', 'city', NULL, NULL, NULL),
        ('payment_event', 'city', NULL, NULL, NULL),
        ('payment_receipt', 'city', NULL, NULL, NULL),
        ('payment_return', 'city', NULL, NULL, NULL),
        ('payment_settlement', 'city', NULL, NULL, NULL),
        ('thread_photo', 'city', 'dispute_id', 'dispute', NULL),
        ('event_inbox', 'city', NULL, NULL, NULL),
        ('account_deletion_request', 'global', NULL, NULL, NULL),
        ('analytics_report_template', 'global', NULL, NULL, NULL),
        ('business_application', 'global', NULL, NULL, NULL),
        ('business_application_event', 'global', NULL, NULL, NULL),
        ('control_audit_log', 'global', NULL, NULL, NULL),
        ('control_client_block', 'global', NULL, NULL, NULL),
        ('control_configuration_event', 'global', NULL, NULL, NULL),
        ('control_operator', 'global', NULL, NULL, NULL),
        ('control_support_note', 'global', NULL, NULL, NULL),
        ('mkt_ai_approval', 'global', NULL, NULL, NULL),
        ('mkt_ai_run', 'global', NULL, NULL, NULL),
        ('mkt_ai_setting', 'global', NULL, NULL, NULL),
        ('mkt_ai_usage', 'global', NULL, NULL, NULL),
        ('mkt_attribution_touch', 'global', NULL, NULL, NULL),
        ('mkt_campaign', 'global', NULL, NULL, NULL),
        ('mkt_campaign_event', 'global', NULL, NULL, NULL),
        ('mkt_consent', 'global', NULL, NULL, NULL),
        ('mkt_consent_event', 'global', NULL, NULL, NULL),
        ('mkt_delivery_pref', 'global', NULL, NULL, NULL),
        ('mkt_event', 'global', NULL, NULL, NULL),
        ('mkt_experiment', 'global', NULL, NULL, NULL),
        ('mkt_experiment_assignment', 'global', NULL, NULL, NULL),
        ('mkt_feature_flag', 'global', NULL, NULL, NULL),
        ('mkt_ledger_entry', 'global', NULL, NULL, NULL),
        ('mkt_promo_code', 'global', NULL, NULL, NULL),
        ('mkt_promo_redemption', 'global', NULL, NULL, NULL),
        ('mkt_push_send', 'global', NULL, NULL, NULL),
        ('mkt_referral', 'global', NULL, NULL, NULL),
        ('mkt_referral_code', 'global', NULL, NULL, NULL),
        ('mkt_referral_program', 'global', NULL, NULL, NULL),
        ('mkt_referral_reward', 'global', NULL, NULL, NULL),
        ('mkt_segment', 'global', NULL, NULL, NULL),
        ('mkt_ad_spend', 'global', NULL, NULL, NULL),
        ('mkt_automation', 'global', NULL, NULL, NULL),
        ('mkt_automation_control', 'global', NULL, NULL, NULL),
        ('mkt_automation_job', 'global', NULL, NULL, NULL),
        ('mkt_automation_run', 'global', NULL, NULL, NULL),
        ('mkt_automation_version', 'global', NULL, NULL, NULL),
        ('mkt_budget_journal', 'global', NULL, NULL, NULL),
        ('mkt_budget_limit', 'global', NULL, NULL, NULL),
        ('mkt_competitor', 'global', NULL, NULL, NULL),
        ('mkt_emergency_stop', 'global', NULL, NULL, NULL),
        ('mkt_followup_task', 'global', NULL, NULL, NULL),
        ('mkt_market_observation', 'global', NULL, NULL, NULL),
        ('mkt_partner_contact_event', 'global', NULL, NULL, NULL),
        ('mkt_partner_lead', 'global', NULL, NULL, NULL),
        ('mkt_partner_stage_event', 'global', NULL, NULL, NULL),
        ('mkt_spend_confirmation', 'global', NULL, NULL, NULL),
        ('fraud_case', 'global', NULL, NULL, NULL),
        ('fraud_case_event', 'global', NULL, NULL, NULL),
        ('risk_rule', 'global', NULL, NULL, NULL),
        ('risk_signal', 'global', NULL, NULL, NULL),
        ('security_event', 'global', NULL, NULL, NULL),
        ('security_incident', 'global', NULL, NULL, NULL),
        ('security_incident_event', 'global', NULL, NULL, NULL),
        ('notification_cursor', 'global', NULL, NULL, NULL),
        ('notification_device', 'global', NULL, NULL, NULL),
        ('notification_preference', 'global', NULL, NULL, NULL),
        ('partner_member_audit', 'global', NULL, NULL, NULL),
        ('payment_method', 'global', NULL, NULL, NULL),
        ('payment_settings_audit', 'global', NULL, NULL, NULL),
        ('service_metadata', 'global', NULL, NULL, NULL),
        ('support_message', 'global', NULL, NULL, NULL),
        ('support_request', 'global', NULL, NULL, NULL),
        ('support_sla_policy', 'global', NULL, NULL, NULL),
        ('user_address', 'global', NULL, NULL, NULL),
        ('user_avatar', 'global', NULL, NULL, NULL),
        ('user_notification_state', 'global', NULL, NULL, NULL),
        ('user_profile', 'global', NULL, NULL, NULL),
        ('event_outbox', 'local', NULL, NULL, NULL),
        ('route_fence', 'local', NULL, NULL, NULL),
        ('zr_database_identity', 'local', NULL, NULL, NULL)
$$;

-- References without a foreign key whose target must travel along.
CREATE FUNCTION city_move_soft_references()
RETURNS TABLE (child text, child_columns text, parent text, parent_columns text)
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        ('notification_outbox', '{device_id}', 'notification_device', '{id}'),
        ('notification_outbox', '{subject,app}', 'notification_preference', '{subject,app}')
$$;

-- True when this database is a shard that does not currently accept writes for the city.
-- Background jobs filter on it, so rows of a moving or moved city never stop the work for other cities.
CREATE FUNCTION city_open(p_city uuid) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF p_city IS NULL OR to_regclass('public.route_fence') IS NULL THEN
        RETURN true;
    END IF;
    RETURN NOT EXISTS (SELECT 1 FROM public.route_fence
                       WHERE domain_code = 'home' AND city_id = p_city AND state <> 'OPEN');
END $$;

-- The write fence on the data itself: whatever a router or a cache believes, a shard that fenced or gave away a city
-- rejects every write of its rows (SQLSTATE ZR001). The advisory lock is the one a fence change takes, so the change
-- waits for writers in flight and later writers see the new state.
CREATE FUNCTION city_move_assert(p_city uuid) RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    fence text;
BEGIN
    IF p_city IS NULL OR to_regclass('public.route_fence') IS NULL THEN
        RETURN;
    END IF;
    PERFORM pg_advisory_xact_lock_shared(public.zr_fence_key('home', p_city));
    SELECT state INTO fence FROM public.route_fence
    WHERE domain_code = 'home' AND city_id = p_city FOR SHARE;
    IF fence <> 'OPEN' THEN
        RAISE EXCEPTION 'city % does not take writes here (%)', p_city, fence USING ERRCODE = 'ZR001';
    END IF;
END $$;

-- TG_ARGV empty: the row's own city_id. Otherwise (reference column, parent table) holding the city.
CREATE FUNCTION city_move_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    version jsonb;
    city uuid;
BEGIN
    -- Without routing installed there is no fence to ask, so the row is not even read.
    IF to_regclass('public.route_fence') IS NULL THEN
        IF TG_OP = 'DELETE' THEN
            RETURN OLD;
        END IF;
        RETURN NEW;
    END IF;
    FOR version IN SELECT v FROM (VALUES (CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END),
                                         (CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END)) t(v)
                   WHERE v IS NOT NULL LOOP
        IF TG_NARGS = 0 THEN
            city := (version ->> 'city_id')::uuid;
        ELSE
            EXECUTE format('SELECT city_id FROM public.%I WHERE id = $1', TG_ARGV[1])
                INTO city USING (version ->> TG_ARGV[0])::uuid;
        END IF;
        PERFORM public.city_move_assert(city);
    END LOOP;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END $$;

-- The name sorts last, so it sees the city_id that the city_key_fill trigger derived.
DO $$
DECLARE t record;
BEGIN
    FOR t IN SELECT * FROM city_move_catalog() WHERE placement = 'city' AND table_name <> 'event_inbox' LOOP
        EXECUTE format('CREATE TRIGGER zz_city_move_guard BEFORE INSERT OR UPDATE OR DELETE ON public.%I '
                       'FOR EACH ROW EXECUTE FUNCTION city_move_guard(%s)', t.table_name,
                       CASE WHEN t.via_table IS NULL THEN ''
                            ELSE format('%L, %L', t.via_column, t.via_table) END);
    END LOOP;
END $$;

-- Removing a device must keep working: queued deliveries of a city that left this shard are the retained copy.
CREATE OR REPLACE FUNCTION notification_device_purge_deliveries() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    DELETE FROM notification_outbox WHERE device_id = OLD.id AND city_open(city_id);
    RETURN NULL;
END;
$$;
