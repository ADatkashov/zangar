-- STEP 3 of the DB order: explicit grants for the runtime role (never default privileges). Run by the migration owner AFTER Flyway succeeded,
-- because it references the tables the migrations created. Idempotent. Replace :runtime_role with the service's runtime role (a plain,
-- lower-case identifier). Flyway history and every other object are intentionally not granted; DELETE/TRUNCATE are not granted either
-- (requests are cancelled/declined by status, never removed).
GRANT USAGE ON SCHEMA public TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON partner, partner_member, service_offer, booking_request, specialist, estimate, estimate_line, booking_photo, review, dispute, service_category, service_offer_image, offer_work, offer_specialist TO :runtime_role;
-- ADR 015: invitations are claimed/revoked by UPDATE; the membership audit is append-only like booking_event.
GRANT SELECT, INSERT, UPDATE ON partner_member_invite TO :runtime_role;
GRANT SELECT, INSERT ON partner_member_audit TO :runtime_role;
-- booking_event is an append-only audit trail: no UPDATE, no DELETE for the runtime role.
GRANT SELECT, INSERT ON booking_event TO :runtime_role;
-- completion_confirmation is insert-only: a confirmation is never changed or removed.
GRANT SELECT, INSERT ON completion_confirmation TO :runtime_role;
-- user_address holds personal data: the owner may really delete it.
GRANT SELECT, INSERT, UPDATE, DELETE ON user_address TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON user_profile TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON user_notification_state TO :runtime_role;
-- support_request is never deleted: Control answers it, the customer reads the answer.
GRANT SELECT, INSERT, UPDATE ON support_request TO :runtime_role;
-- partner_schedule is configuration the partner replaces as a whole: DELETE is needed.
GRANT SELECT, INSERT, UPDATE, DELETE ON partner_schedule TO :runtime_role;
-- specialist_schedule likewise: per-specialist working hours replaced as a whole.
GRANT SELECT, INSERT, UPDATE, DELETE ON specialist_schedule TO :runtime_role;
-- specialist_time_off: a period is added or removed, never edited.
GRANT SELECT, INSERT, DELETE ON specialist_time_off TO :runtime_role;
-- booking_call_session: append-only call requests (no UPDATE/DELETE in the domain yet).
GRANT SELECT, INSERT ON booking_call_session TO :runtime_role;
-- Client Home: cities and banners are configuration that Control creates and edits (audited), never deletes; favourites are really deleted by their owner.
-- The REVOKE drops the column grant a database upgraded from the earlier file still holds, so it matches a clean install.
REVOKE UPDATE ON home_banner FROM :runtime_role;
GRANT SELECT, INSERT, UPDATE ON city, home_banner TO :runtime_role;
GRANT SELECT, INSERT, DELETE ON user_favorite TO :runtime_role;
GRANT USAGE ON SEQUENCE booking_event_id_seq TO :runtime_role;
REVOKE ALL ON flyway_schema_history FROM :runtime_role;
GRANT SELECT, INSERT, UPDATE ON business_application TO :runtime_role;
GRANT SELECT, INSERT ON business_application_event TO :runtime_role;
-- Client checkout: order numbers come from a sequence; problem photos are removed by their owner while unattached; drafts are replaced and deleted.
GRANT USAGE ON SEQUENCE order_number_seq TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON order_photo, order_draft TO :runtime_role;
-- Client orders: review photos are removed by their owner while unattached to a review.
GRANT SELECT, INSERT, UPDATE, DELETE ON review_photo TO :runtime_role;
-- A specialist removes a wrong work photo while the job is still open.
GRANT DELETE ON booking_photo TO :runtime_role;
-- Payments: intents move through their lifecycle, events are append-only, saved methods are deleted by their owner.
GRANT SELECT, INSERT, UPDATE ON payment_intent TO :runtime_role;
GRANT SELECT, INSERT ON payment_event TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON payment_method TO :runtime_role;
-- Settlement legs are append-only accounting records (payable/commission/clawback), never edited or deleted.
GRANT SELECT, INSERT ON payment_settlement TO :runtime_role;
-- Threads: messages are append-only; thread photos are removed by their owner while unattached to a message.
GRANT SELECT, INSERT ON dispute_message, support_message TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON thread_photo TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON notification_device, notification_outbox TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON notification_preference, notification_cursor TO :runtime_role;
GRANT SELECT, INSERT ON notification_seen TO :runtime_role;
-- Marketing & Growth (ADR 014): feature flags, campaigns, promo codes and redemptions are updated by the service; history, ledger and events are append-only.
GRANT SELECT, INSERT, UPDATE ON mkt_feature_flag, mkt_campaign, mkt_promo_code, mkt_promo_redemption TO :runtime_role;
GRANT SELECT, INSERT ON mkt_campaign_event, mkt_ledger_entry, mkt_event TO :runtime_role;
GRANT USAGE ON SEQUENCE mkt_campaign_event_id_seq, mkt_ledger_entry_id_seq, mkt_event_id_seq TO :runtime_role;
GRANT SELECT, INSERT ON commission_rule TO :runtime_role;
-- AI Marketing (advisory only): settings are updated by Control; runs are written once; usage is append-only.
GRANT SELECT, UPDATE ON mkt_ai_setting TO :runtime_role;
GRANT SELECT, INSERT ON mkt_ai_run, mkt_ai_usage TO :runtime_role;
GRANT USAGE ON SEQUENCE mkt_ai_usage_id_seq TO :runtime_role;
-- AI approvals: rows are inserted and moved along the guarded status graph; never deleted.
GRANT SELECT, INSERT, UPDATE ON mkt_ai_approval TO :runtime_role;
-- Referral program: configuration and referral status are updated; codes are insert-only; rewards are append-only.
GRANT SELECT, UPDATE ON mkt_referral_program TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON mkt_referral TO :runtime_role;
GRANT SELECT, INSERT ON mkt_referral_code, mkt_referral_reward TO :runtime_role;
GRANT SELECT, INSERT ON payment_receipt TO :runtime_role;
-- Marketing consent and segments: consent is upserted, its history is append-only; segments are managed by Control.
GRANT SELECT, INSERT, UPDATE ON mkt_consent, mkt_delivery_pref TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON mkt_audience_consent, mkt_audience_delivery_pref, mkt_audience_member TO :runtime_role;
GRANT SELECT, INSERT ON mkt_consent_event TO :runtime_role;
GRANT USAGE ON SEQUENCE mkt_consent_event_id_seq TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON mkt_segment TO :runtime_role;
-- Marketing push ledger: rows are claimed (insert) and finished (update); never deleted.
GRANT SELECT, INSERT, UPDATE ON mkt_push_send TO :runtime_role;
-- Attribution touches are append-only.
GRANT SELECT, INSERT ON mkt_attribution_touch TO :runtime_role;
GRANT USAGE ON SEQUENCE mkt_attribution_touch_id_seq TO :runtime_role;
-- Marketing budgets (V93): limits and the emergency stop row are updated; spend, confirmations and the journal are append-only.
GRANT SELECT, INSERT, UPDATE ON mkt_budget_limit TO :runtime_role;
GRANT SELECT, UPDATE ON mkt_emergency_stop TO :runtime_role;
GRANT SELECT, INSERT ON mkt_ad_spend, mkt_spend_confirmation, mkt_budget_journal TO :runtime_role;
GRANT USAGE ON SEQUENCE mkt_ad_spend_id_seq, mkt_budget_journal_id_seq TO :runtime_role;
-- A/B experiments: assignments are append-only.
GRANT SELECT, INSERT, UPDATE ON mkt_experiment TO :runtime_role;
GRANT SELECT, INSERT ON mkt_experiment_assignment TO :runtime_role;
-- Order execution report (V69): stages and the master comment are updated in place; a revised estimate replaces its own lines.
GRANT SELECT, INSERT, UPDATE ON order_stage, order_work_note TO :runtime_role;
GRANT DELETE ON estimate_line TO :runtime_role;
-- Service lifecycle (V70): add-ons are retired with active=false, view counters are upserted; nothing is deleted.
GRANT SELECT, INSERT, UPDATE ON offer_addon, offer_view_daily TO :runtime_role;
-- ADR-016 Control operators: roles are changed/deactivated by UPDATE (never deleted); the audit log is append-only.
GRANT SELECT, INSERT, UPDATE ON control_operator TO :runtime_role;
GRANT SELECT, INSERT ON control_audit_log TO :runtime_role;
GRANT USAGE ON SEQUENCE control_audit_log_id_seq TO :runtime_role;
-- ADR-017 client blocks: inserted by Control, removed on unblock (the audit log keeps the history).
GRANT SELECT, INSERT, DELETE ON control_client_block TO :runtime_role;
-- Control catalog editor and specialist connection requests (V72): attributes are upserted/deactivated, requests are decided by UPDATE; the
-- open-request trigger inserts as the writing role. Never deleted.
GRANT SELECT, INSERT, UPDATE ON service_offer_attribute, specialist_connection_request TO :runtime_role;
-- Control review complaints, reply threads and specialist documents (V69): complaints are decided by UPDATE, replies are append-only,
-- documents are read here (intake belongs to the Pro app).
GRANT SELECT, INSERT, UPDATE ON review_complaint TO :runtime_role;
GRANT USAGE ON SEQUENCE review_complaint_seq_seq TO :runtime_role;
GRANT SELECT, INSERT ON review_reply TO :runtime_role;
GRANT SELECT ON specialist_document TO :runtime_role;
-- Control geography (V70): zones and districts are edited by UPDATE; the zone's district/category links are replaced wholesale on save
-- (configuration only, no personal data), so these two link tables also get DELETE.
GRANT SELECT, INSERT, UPDATE ON geo_district, geo_zone TO :runtime_role;
GRANT SELECT, INSERT, DELETE ON geo_zone_district, geo_zone_category TO :runtime_role;
-- Control support SLA policy (V71) is read-only configuration; priority and assignment live on support_request (already granted).
GRANT SELECT ON support_sla_policy TO :runtime_role;
-- Control dispute decision ledger (V75): append-only idempotency record of a decision with its optional refund.
GRANT SELECT, INSERT ON control_dispute_decision TO :runtime_role;
-- Control audit trails (V37, V38): append-only. The missing grant made review publication and every audited Control change fail at runtime.
GRANT SELECT, INSERT ON review_moderation_event, control_configuration_event TO :runtime_role;
GRANT USAGE ON SEQUENCE review_moderation_event_id_seq, control_configuration_event_id_seq TO :runtime_role;
-- Report templates and maintenance state (V67): templates are saved and deleted; maintenance is one seeded row changed by UPDATE only.
GRANT SELECT, INSERT, DELETE ON analytics_report_template TO :runtime_role;
GRANT SELECT, UPDATE ON platform_maintenance TO :runtime_role;
-- Control order actions and internal notes (V68): an idempotency ledger and append-only notes.
GRANT SELECT, INSERT ON control_order_action, booking_control_note TO :runtime_role;
-- Internal support notes (V78) are append-only: no UPDATE or DELETE for the runtime role.
GRANT SELECT, INSERT ON control_support_note TO :runtime_role;
-- Control order settings (V77): one seeded row changed by UPDATE only.
GRANT SELECT, UPDATE ON control_order_policy TO :runtime_role;
-- Client avatar (V79): the owner replaces and removes it. Account deletion requests are changed by status, never removed.
GRANT SELECT, INSERT, UPDATE, DELETE ON user_avatar TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON account_deletion_request TO :runtime_role;
-- Executing an account deletion removes the person's own profile and marketing preferences.
GRANT DELETE ON user_profile, mkt_consent, mkt_delivery_pref TO :runtime_role;

-- Direct payment (V81): method settings and returns change state; collector grants are revoked by deleting; audit is append-only.
GRANT SELECT, INSERT, UPDATE ON partner_payment_method, payment_return TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON payment_collector TO :runtime_role;
GRANT SELECT, INSERT ON payment_settings_audit TO :runtime_role;
GRANT USAGE, SELECT ON SEQUENCE payment_settings_audit_id_seq TO :runtime_role;
-- Home management (V82): configuration is edited by Control; a collection's service list is replaced wholesale; the customer's
-- recently viewed services are personal data and may be deleted.
GRANT SELECT, INSERT, UPDATE, DELETE ON home_section, home_collection_item, user_service_view, user_favorite_master TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON home_collection, home_special_offer TO :runtime_role;
-- Realtime signals (V83): written by triggers in the writer's transaction, read for delivery and replay, purged by age.
GRANT SELECT, INSERT, DELETE ON realtime_event TO :runtime_role;
GRANT USAGE ON SEQUENCE realtime_event_id_seq TO :runtime_role;
-- Order chat (V84): messages are append-only, receipts only move forward.
GRANT SELECT, INSERT ON order_chat_message TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON order_chat_receipt TO :runtime_role;
GRANT USAGE ON SEQUENCE order_chat_message_seq_seq TO :runtime_role;
-- Specialist location on the way (V83): the latest point only, removed when the trip ends or sharing stops.
GRANT SELECT, INSERT, UPDATE, DELETE ON specialist_location TO :runtime_role;
-- Verticals of the super app: Control edits the seeded rows (no new codes, no deletes) and replaces their city list.
GRANT SELECT, UPDATE ON vertical TO :runtime_role;
GRANT SELECT, INSERT, DELETE ON vertical_city TO :runtime_role;
-- Partition maintenance (history tables are partitioned by month): the runtime role has no DDL; these SECURITY DEFINER
-- functions only add future partitions of an allowlist and report coverage. Grants on the parent tables cover partitions.
GRANT EXECUTE ON FUNCTION partition_ensure_months(text, integer) TO :runtime_role;
GRANT EXECUTE ON FUNCTION partition_status() TO :runtime_role;
-- Optional realtime_event retention (OFF by default in the application).
GRANT EXECUTE ON FUNCTION partition_drop_expired(text, integer) TO :runtime_role;
-- Partner CRM and market intelligence (V95): leads and catalogue rows are updated (erasure anonymises, archive hides),
-- stage and contact history are append-only; nothing is deleted.
GRANT SELECT, INSERT, UPDATE ON mkt_partner_lead, mkt_competitor, mkt_market_observation TO :runtime_role;
GRANT SELECT, INSERT ON mkt_partner_stage_event, mkt_partner_contact_event TO :runtime_role;
GRANT USAGE ON SEQUENCE mkt_partner_stage_event_id_seq, mkt_partner_contact_event_id_seq TO :runtime_role;
-- Marketing automation (V94): scenarios, versions and jobs change state; run history is append-only. A job of a deleted account is erased.
GRANT SELECT, INSERT, UPDATE ON mkt_automation, mkt_automation_version, mkt_followup_task TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON mkt_automation_job TO :runtime_role;
GRANT SELECT, UPDATE ON mkt_automation_control TO :runtime_role;
GRANT SELECT, INSERT ON mkt_automation_run TO :runtime_role;
-- Security & Trust (V96): events, timelines, rule versions and signals are append-only; incidents and fraud cases change state.
GRANT SELECT, INSERT ON security_event, security_incident_event, risk_rule, risk_signal, fraud_case_event TO :runtime_role;
GRANT SELECT, INSERT ON security_policy_version, security_policy_decision TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON security_incident, fraud_case TO :runtime_role;
-- V124: signals and cases are removed only with the account they describe (the database checks it).
GRANT DELETE ON risk_signal, fraud_case, fraud_case_event TO :runtime_role;
-- Removing a company member ends their access; partner_member_audit keeps the history.
GRANT DELETE ON partner_member TO :runtime_role;
-- Content library and agent tasks (V104): items and tasks change state; content versions and events are append-only; nothing is deleted.
GRANT SELECT, INSERT, UPDATE ON mkt_content_item, mkt_ai_agent_task TO :runtime_role;
GRANT SELECT, INSERT ON mkt_content_version, mkt_content_event TO :runtime_role;
GRANT USAGE ON SEQUENCE mkt_content_event_id_seq TO :runtime_role;
-- Account restrictions and appeals (V121): each row changes once (ended, decided); nothing is deleted.
GRANT SELECT, INSERT, UPDATE ON account_restriction, restriction_appeal TO :runtime_role;
-- Verification (V122): documents can be removed while the request is a draft; the history is append-only.
GRANT SELECT, INSERT, UPDATE ON verification_request TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON verification_document TO :runtime_role;
GRANT SELECT, INSERT ON verification_event TO :runtime_role;
GRANT UPDATE (reason, actor_subject) ON verification_event TO :runtime_role;
-- Privacy (V123): acceptances and data exports are insert-only; executing an account deletion removes the person's rows.
GRANT SELECT, INSERT, DELETE ON legal_acceptance, account_data_export TO :runtime_role;
-- Retention of unprocessed partner leads with action=delete (V116): the history triggers still refuse every other delete.
GRANT DELETE ON mkt_partner_lead, mkt_partner_stage_event, mkt_partner_contact_event TO :runtime_role;
-- External provider spend counters and created network campaigns (V117, V118).
GRANT SELECT, INSERT, UPDATE ON mkt_provider_usage, mkt_provider_campaign TO :runtime_role;
-- Deep link registry and its anonymous daily counters (V119).
GRANT SELECT, INSERT, UPDATE ON mkt_deep_link, mkt_deep_link_daily TO :runtime_role;
-- Global data channel (V120, V130): delivered outbox rows are purged; versions are kept. Projections of the platform
-- streams are replaced and removed; erasure work ends by deleting its row.
GRANT SELECT, INSERT, UPDATE, DELETE ON global_outbox TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON global_aggregate_version TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON global_projection, global_cursor, global_restriction TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON global_erasure, global_backfill, global_reconciliation TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON global_city, global_company TO :runtime_role;
-- The erasure log is never deleted from by the service.
GRANT SELECT, INSERT, UPDATE ON global_erasure_log TO :runtime_role;
