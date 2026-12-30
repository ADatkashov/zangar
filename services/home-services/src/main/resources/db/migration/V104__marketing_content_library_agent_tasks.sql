-- Marketing content library and persisted AI agent tasks (ADR-014). Expand-only: new tables, nothing existing changes.
-- Nothing here is published or sent anywhere: "scheduled" is a calendar date for people. Actors are operator subjects and the
-- texts are redacted or operator-written; no consumer data is stored. Rows are kept (no automatic retention), like mkt_ai_run.
CREATE TABLE mkt_ai_agent_task (
    id                  uuid PRIMARY KEY,
    agent               text        NOT NULL CHECK (agent ~ '^[a-z][a-z_]{2,39}$'),
    action              text        NOT NULL CHECK (action ~ '^[a-z][a-z_]{2,39}$'),
    status              text        NOT NULL CHECK (status IN ('PENDING', 'SUCCEEDED', 'FAILED')),
    brief_redacted      text        NOT NULL CHECK (length(brief_redacted) <= 2000),
    output              text        CHECK (length(output) <= 4000),
    mock                boolean     NOT NULL DEFAULT false,
    requires_approval   boolean     NOT NULL,
    injection_suspected boolean     NOT NULL,
    failure_code        text        CHECK (length(failure_code) <= 60),
    requested_by        text        NOT NULL CHECK (length(requested_by) BETWEEN 1 AND 128),
    created_at          timestamptz NOT NULL DEFAULT current_timestamp,
    completed_at        timestamptz,
    review_status       text        NOT NULL CHECK (review_status IN ('NOT_REQUIRED', 'PENDING', 'APPROVED', 'REJECTED')),
    reviewed_by         text        CHECK (length(reviewed_by) BETWEEN 1 AND 128 AND reviewed_by NOT LIKE 'agent:%'),
    reviewed_at         timestamptz,
    review_note         text        CHECK (length(review_note) <= 300),
    CHECK ((review_status IN ('APPROVED', 'REJECTED')) = (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)),
    CHECK ((review_status = 'NOT_REQUIRED') = (NOT requires_approval)),
    CHECK (review_status NOT IN ('APPROVED', 'REJECTED') OR status = 'SUCCEEDED')
);
CREATE INDEX ix_mkt_ai_agent_task_created ON mkt_ai_agent_task (created_at DESC, id);
CREATE INDEX ix_mkt_ai_agent_task_review ON mkt_ai_agent_task (review_status, created_at DESC);

CREATE FUNCTION mkt_ai_agent_task_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'mkt_ai_agent_task rows are never deleted' USING ERRCODE = '23000';
    END IF;
    IF (NEW.id, NEW.agent, NEW.action, NEW.brief_redacted, NEW.requires_approval, NEW.requested_by, NEW.created_at)
       IS DISTINCT FROM (OLD.id, OLD.agent, OLD.action, OLD.brief_redacted, OLD.requires_approval, OLD.requested_by, OLD.created_at)
       OR (OLD.status <> 'PENDING' AND (NEW.status, NEW.output, NEW.mock, NEW.failure_code)
           IS DISTINCT FROM (OLD.status, OLD.output, OLD.mock, OLD.failure_code))
       OR (OLD.review_status IN ('APPROVED', 'REJECTED') AND (NEW.review_status, NEW.reviewed_by, NEW.reviewed_at, NEW.review_note)
           IS DISTINCT FROM (OLD.review_status, OLD.reviewed_by, OLD.reviewed_at, OLD.review_note)) THEN
        RAISE EXCEPTION 'a finished or reviewed agent task is immutable' USING ERRCODE = '23000';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER mkt_ai_agent_task_guard BEFORE UPDATE OR DELETE ON mkt_ai_agent_task
    FOR EACH ROW EXECUTE FUNCTION mkt_ai_agent_task_guard();

CREATE TABLE mkt_content_item (
    id              uuid PRIMARY KEY,
    content_type    text        NOT NULL CHECK (content_type IN ('social_post', 'landing_page', 'email_copy', 'push_copy',
                                'ad_text', 'seo_aso')),
    status          text        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'review_required', 'approved', 'scheduled',
                                'rejected', 'archived')),
    current_version integer     NOT NULL DEFAULT 1 CHECK (current_version >= 1),
    scheduled_on    date,
    source_task_id  uuid        UNIQUE REFERENCES mkt_ai_agent_task (id),
    created_by      text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at      timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at      timestamptz NOT NULL DEFAULT current_timestamp,
    submitted_by    text,
    decided_by      text        CHECK (decided_by NOT LIKE 'agent:%'),
    decided_at      timestamptz,
    decision_note   text        CHECK (length(decision_note) <= 300),
    CHECK ((status = 'scheduled') = (scheduled_on IS NOT NULL)),
    CHECK (status NOT IN ('approved', 'scheduled') OR (decided_by IS NOT NULL AND decided_by <> created_by))
);
CREATE INDEX ix_mkt_content_item_list ON mkt_content_item (updated_at DESC, id);
CREATE INDEX ix_mkt_content_item_status ON mkt_content_item (status, scheduled_on);

-- One row per saved text: the content and its links as they were. Append-only.
CREATE TABLE mkt_content_version (
    item_id     uuid        NOT NULL REFERENCES mkt_content_item (id),
    version     integer     NOT NULL CHECK (version >= 1),
    name        text        NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
    variants    jsonb       NOT NULL CHECK (jsonb_typeof(variants) = 'object' AND pg_column_size(variants) <= 100000),
    cities      text[]      NOT NULL DEFAULT '{}',
    services    text[]      NOT NULL DEFAULT '{}',
    campaign_id uuid        REFERENCES mkt_campaign (id),
    author      text        NOT NULL CHECK (length(author) BETWEEN 1 AND 128),
    created_at  timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (item_id, version)
);
CREATE INDEX ix_mkt_content_version_campaign ON mkt_content_version (campaign_id) WHERE campaign_id IS NOT NULL;

CREATE TABLE mkt_content_event (
    id          bigserial PRIMARY KEY,
    item_id     uuid        NOT NULL REFERENCES mkt_content_item (id),
    action      text        NOT NULL,
    from_status text,
    to_status   text        NOT NULL,
    version     integer     NOT NULL,
    note        text        CHECK (length(note) <= 300),
    actor       text        NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX ix_mkt_content_event ON mkt_content_event (item_id, id);

CREATE FUNCTION mkt_content_history_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
CREATE TRIGGER mkt_content_version_append_only BEFORE UPDATE OR DELETE ON mkt_content_version
    FOR EACH ROW EXECUTE FUNCTION mkt_content_history_immutable();
CREATE TRIGGER mkt_content_event_append_only BEFORE UPDATE OR DELETE ON mkt_content_event
    FOR EACH ROW EXECUTE FUNCTION mkt_content_history_immutable();

-- The new tables stay on their shard: a city move must know every table (V100, V101).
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
        ('mkt_ai_agent_task', 'global', NULL, NULL, NULL),
        ('mkt_content_event', 'global', NULL, NULL, NULL),
        ('mkt_content_item', 'global', NULL, NULL, NULL),
        ('mkt_content_version', 'global', NULL, NULL, NULL),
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
