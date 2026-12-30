-- ADR-024, owner decision 2026-12-29 (technical, reversible): the primary home shard owns company-level and
-- person-level data that spans cities; other shards hold read copies that the service keeps current
-- (docs/database/SHARD_ROUTING.md). Adds three per-shard tables, functions and triggers; no existing row changes.
-- Until a peer is registered nothing is captured and nothing is refused.
SET LOCAL lock_timeout = '10s';

CREATE TABLE home_replica_peer (
    peer          text PRIMARY KEY CHECK (length(peer) BETWEEN 1 AND 64),
    registered_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

-- What still has to reach each peer: the key of a changed row, never its content.
CREATE TABLE home_replica_queue (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    peer       text NOT NULL REFERENCES home_replica_peer (peer) ON DELETE CASCADE,
    table_name text NOT NULL,
    row_key    jsonb NOT NULL
);
CREATE INDEX home_replica_queue_peer ON home_replica_queue (peer, id);

-- A row here makes this database a read copy of the primary-owned tables.
CREATE TABLE home_read_copy (
    singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
    since     timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE OR REPLACE FUNCTION city_move_catalog()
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
        ('zr_database_identity', 'local', NULL, NULL, NULL),
        ('home_replica_peer', 'local', NULL, NULL, NULL),
        ('home_replica_queue', 'local', NULL, NULL, NULL),
        ('home_read_copy', 'local', NULL, NULL, NULL)
$$;

-- Readable like every service table; they hold shard codes and row keys, never row content. Only the functions below
-- change them, so no runtime grant has to name them.
GRANT SELECT ON home_replica_peer, home_replica_queue, home_read_copy TO PUBLIC;

-- The replication functions run with the owner's rights: only the service's own login, which may change profiles,
-- can use them.
CREATE FUNCTION home_replica_require_service() RETURNS void
LANGUAGE plpgsql STABLE SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF NOT has_table_privilege(session_user, 'public.user_profile', 'UPDATE') THEN
        RAISE insufficient_privilege;
    END IF;
END $$;

-- A specialist belongs to the city of the company, not of the service. All bookings of one person must be decided by
-- one shard, or two shards can give the same person the same time: a city whose companies share specialists with
-- another city cannot move. Only counts leave this function.
CREATE FUNCTION city_move_blockers(p_city uuid) RETURNS SETOF text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT format('%s companies serve this city with specialists who belong elsewhere or to no city', n)
    FROM (SELECT count(DISTINCT s.partner_id) AS n FROM public.specialist s
          JOIN public.service_offer o ON o.partner_id = s.partner_id AND o.city_id = p_city
          WHERE s.active AND s.city_id IS DISTINCT FROM p_city) a
    WHERE n > 0
    UNION ALL
    SELECT format('%s companies have specialists of this city who also serve another city', n)
    FROM (SELECT count(DISTINCT s.partner_id) AS n FROM public.specialist s
          JOIN public.service_offer o ON o.partner_id = s.partner_id AND o.city_id IS DISTINCT FROM p_city
          WHERE s.active AND s.city_id = p_city) b
    WHERE n > 0
$$;

-- The same rule after a move: while this database has given a city away or is a read copy, a company with working
-- specialists offers services only in their city (SQLSTATE ZR001, answered as 503). A single shard is not limited.
CREATE FUNCTION one_city_specialists_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    split boolean;
BEGIN
    split := EXISTS (SELECT 1 FROM public.home_read_copy) OR EXISTS (SELECT 1 FROM public.home_replica_peer);
    -- route_fence exists only with routing installed, and plpgsql plans an expression as a whole.
    IF NOT split AND to_regclass('public.route_fence') IS NOT NULL THEN
        split := EXISTS (SELECT 1 FROM public.route_fence WHERE domain_code = 'home' AND state <> 'OPEN');
    END IF;
    IF NOT split THEN
        RETURN NEW;
    END IF;
    IF TG_TABLE_NAME = 'specialist' THEN
        split := NEW.active AND EXISTS (SELECT 1 FROM public.service_offer o
                                        WHERE o.partner_id = NEW.partner_id AND o.city_id IS DISTINCT FROM NEW.city_id);
    ELSE
        split := EXISTS (SELECT 1 FROM public.specialist s WHERE s.partner_id = NEW.partner_id AND s.active
                         AND s.city_id IS DISTINCT FROM NEW.city_id);
    END IF;
    IF split THEN
        RAISE EXCEPTION 'specialists of one company cannot serve cities of different shards' USING ERRCODE = 'ZR001';
    END IF;
    RETURN NEW;
END $$;

-- The names sort last, so city_id is already derived.
CREATE TRIGGER zz_one_city_specialists BEFORE INSERT OR UPDATE OF partner_id, city_id ON service_offer
    FOR EACH ROW EXECUTE FUNCTION one_city_specialists_guard();
CREATE TRIGGER zz_one_city_specialists BEFORE INSERT OR UPDATE OF partner_id, city_id, active ON specialist
    FOR EACH ROW EXECUTE FUNCTION one_city_specialists_guard();

CREATE FUNCTION home_replica_tables() RETURNS TABLE (table_name text, key_columns text[])
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        ('city', '{slug}'::text[]),
        ('commission_rule', '{revision}'::text[]),
        ('control_order_policy', '{id}'::text[]),
        ('home_banner', '{id}'::text[]),
        ('home_collection', '{id}'::text[]),
        ('home_section', '{city,section_key}'::text[]),
        ('platform_maintenance', '{id}'::text[]),
        ('service_category', '{id}'::text[]),
        ('vertical', '{code}'::text[]),
        ('vertical_city', '{code,city}'::text[]),
        ('partner', '{id}'::text[]),
        ('partner_member', '{subject}'::text[]),
        ('partner_member_invite', '{id}'::text[]),
        ('partner_payment_method', '{partner_id,kind}'::text[]),
        ('partner_schedule', '{partner_id,weekday}'::text[]),
        ('user_profile', '{subject}'::text[]),
        ('payment_method', '{id}'::text[]),
        ('notification_device', '{id}'::text[]),
        ('notification_preference', '{subject,app}'::text[]),
        ('control_operator', '{subject}'::text[]),
        ('control_client_block', '{subject}'::text[]),
        ('support_request', '{id}'::text[]),
        ('support_message', '{id}'::text[]),
        ('mkt_campaign', '{id}'::text[]),
        ('mkt_promo_code', '{id}'::text[]),
        ('mkt_promo_redemption', '{id}'::text[]),
        ('mkt_ledger_entry', '{id}'::text[])
$$;

CREATE FUNCTION home_replica_match(p_key text[]) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
    SELECT string_agg(format('t.%1$I IS NOT DISTINCT FROM k.%1$I', c), ' AND ') FROM unnest(p_key) c
$$;
-- A primary key is never null: plain equality lets these lookups use its index.
CREATE FUNCTION home_replica_match(p_table text, p_key text[]) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE WHEN p_table = 'home_section' THEN home_replica_match(p_key)
                ELSE (SELECT string_agg(format('t.%1$I = k.%1$I', c), ' AND ') FROM unnest(p_key) c) END
$$;

CREATE FUNCTION home_replica_capture() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    version jsonb;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.home_replica_peer) THEN
        RETURN NULL; -- one shard: nothing to send, so the row is not even read
    END IF;
    FOR version IN SELECT DISTINCT (SELECT jsonb_object_agg(c, v -> c) FROM unnest(TG_ARGV) c)
                   FROM (VALUES (CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END),
                                (CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END)) t(v)
                   WHERE v IS NOT NULL LOOP
        INSERT INTO public.home_replica_queue (peer, table_name, row_key)
        SELECT peer, TG_TABLE_NAME, version FROM public.home_replica_peer;
    END LOOP;
    RETURN NULL;
END $$;

CREATE FUNCTION home_is_read_copy() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT EXISTS (SELECT 1 FROM public.home_read_copy)
$$;

-- On a read copy the application may not write primary-owned rows (SQLSTATE ZR001, answered as 503). The table owner
-- (migrations) may; a city move and the replicator run with triggers off.
CREATE FUNCTION home_read_copy_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF public.home_is_read_copy()
            AND NOT pg_has_role(current_user, (SELECT relowner FROM pg_class WHERE oid = TG_RELID), 'USAGE') THEN
        RAISE EXCEPTION '% is written on the primary shard only', TG_TABLE_NAME USING ERRCODE = 'ZR001';
    END IF;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END $$;

DO $$
DECLARE t record;
BEGIN
    FOR t IN SELECT table_name, (SELECT string_agg(quote_literal(c), ', ') FROM unnest(key_columns) c) AS args
             FROM home_replica_tables() LOOP
        EXECUTE format('CREATE TRIGGER zy_replica_capture AFTER INSERT OR UPDATE OR DELETE ON public.%I '
                       'FOR EACH ROW EXECUTE FUNCTION home_replica_capture(%s)', t.table_name, t.args);
        EXECUTE format('CREATE TRIGGER aa_read_copy_guard BEFORE INSERT OR UPDATE OR DELETE ON public.%I '
                       'FOR EACH ROW EXECUTE FUNCTION home_read_copy_guard()', t.table_name);
    END LOOP;
END $$;

-- Operator step on the new shard (owner only).
CREATE FUNCTION home_replica_become_copy() RETURNS void
LANGUAGE sql SET search_path = pg_catalog, public, pg_temp AS $$
    INSERT INTO public.home_read_copy DEFAULT VALUES ON CONFLICT DO NOTHING
$$;

-- Operator step on the primary (owner only): registers the peer and queues every row for it.
CREATE FUNCTION home_replica_register(p_peer text) RETURNS void
LANGUAGE plpgsql SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE t record;
BEGIN
    IF public.home_is_read_copy() THEN
        RAISE EXCEPTION 'a read copy has no peers';
    END IF;
    INSERT INTO public.home_replica_peer (peer) VALUES (p_peer) ON CONFLICT DO NOTHING;
    FOR t IN SELECT table_name, (SELECT string_agg(format('%L, x.%I', c, c), ', ') FROM unnest(key_columns) c) AS pairs
             FROM public.home_replica_tables() LOOP
        EXECUTE format('INSERT INTO public.home_replica_queue (peer, table_name, row_key) '
                       'SELECT $1, %L, jsonb_build_object(%s) FROM public.%I x', t.table_name, t.pairs, t.table_name)
            USING p_peer;
    END LOOP;
END $$;

-- The oldest queued keys of a peer with the row as it is now (null: it is gone). One statement per row under one
-- transaction advisory lock, so only one instance replicates to a peer at a time.
CREATE FUNCTION home_replica_pending(p_peer text, p_limit integer)
RETURNS TABLE (id bigint, table_name text, row_key jsonb, row_data jsonb)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE q record;
BEGIN
    PERFORM public.home_replica_require_service();
    IF NOT pg_try_advisory_xact_lock(hashtext('home.replica'), hashtext(p_peer)) THEN
        RETURN;
    END IF;
    FOR q IN SELECT c.id, c.table_name, c.row_key, r.key_columns FROM public.home_replica_queue c
             JOIN public.home_replica_tables() r ON r.table_name = c.table_name
             WHERE c.peer = p_peer ORDER BY c.id LIMIT p_limit LOOP
        id := q.id;
        table_name := q.table_name;
        row_key := q.row_key;
        row_data := NULL;
        EXECUTE format('SELECT to_jsonb(t) FROM public.%I t, jsonb_populate_record(NULL::public.%I, $1) k WHERE %s',
                       q.table_name, q.table_name, public.home_replica_match(q.table_name, q.key_columns))
            INTO row_data USING q.row_key;
        RETURN NEXT;
    END LOOP;
END $$;

CREATE FUNCTION home_replica_done(p_ids bigint[]) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    PERFORM public.home_replica_require_service();
    DELETE FROM public.home_replica_queue WHERE id = ANY (p_ids);
END $$;

-- Applies one row on a read copy; refuses anywhere else. Triggers are off for the transaction, so copied history
-- raises no push, realtime or foreign key action here (the primary already ran them). The function owner needs SET on
-- session_replication_role.
CREATE FUNCTION home_replica_apply(p_table text, p_key jsonb, p_row jsonb) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    key text[];
    columns text;
    found_rows bigint;
BEGIN
    PERFORM public.home_replica_require_service();
    IF NOT public.home_is_read_copy() THEN
        RAISE EXCEPTION 'this database is not a read copy' USING ERRCODE = 'ZR001';
    END IF;
    SELECT r.key_columns INTO STRICT key FROM public.home_replica_tables() r WHERE r.table_name = p_table;
    PERFORM set_config('session_replication_role', 'replica', true);
    IF p_row IS NULL THEN
        EXECUTE format('DELETE FROM public.%I t USING jsonb_populate_record(NULL::public.%I, $1) k WHERE %s',
                       p_table, p_table, public.home_replica_match(p_table, key)) USING p_key;
    ELSE
        SELECT string_agg(quote_ident(a.attname), ', ' ORDER BY a.attnum) INTO columns FROM pg_attribute a
        WHERE a.attrelid = format('public.%I', p_table)::regclass AND a.attnum > 0 AND NOT a.attisdropped
          AND a.attgenerated = '' AND a.attidentity <> 'a';
        EXECUTE format('UPDATE public.%I t SET (%s) = (SELECT %s FROM jsonb_populate_record(NULL::public.%I, $1)) '
                       'FROM jsonb_populate_record(NULL::public.%I, $2) k WHERE %s',
                       p_table, columns, columns, p_table, p_table, public.home_replica_match(p_table, key))
            USING p_row, p_key;
        GET DIAGNOSTICS found_rows = ROW_COUNT;
        IF found_rows = 0 THEN
            SELECT string_agg(quote_ident(a.attname), ', ' ORDER BY a.attnum) INTO columns FROM pg_attribute a
            WHERE a.attrelid = format('public.%I', p_table)::regclass AND a.attnum > 0 AND NOT a.attisdropped
              AND a.attgenerated = '';
            EXECUTE format('INSERT INTO public.%I (%s) OVERRIDING SYSTEM VALUE '
                           'SELECT %s FROM jsonb_populate_record(NULL::public.%I, $1)',
                           p_table, columns, columns, p_table) USING p_row;
        END IF;
    END IF;
    PERFORM set_config('session_replication_role', 'origin', true);
END $$;

REVOKE ALL ON FUNCTION home_replica_become_copy(), home_replica_register(text) FROM PUBLIC;
