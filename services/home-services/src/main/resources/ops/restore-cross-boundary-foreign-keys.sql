-- Restores the eight foreign keys removed by the cross-boundary migration. Run by the migration owner with psql -v ON_ERROR_STOP=1,
-- only while parent and child are still in one database. Resolve orphans first; the script never changes data.
-- To restore a single constraint, run only its two ALTER TABLE statements.
BEGIN;
SET LOCAL lock_timeout = '10s';
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM cross_boundary_orphans() o WHERE o.orphans > 0) THEN
        RAISE EXCEPTION 'resolve the rows reported by cross_boundary_orphans() first';
    END IF;
END;
$$;
ALTER TABLE business_application ADD CONSTRAINT business_application_partner_id_fkey
    FOREIGN KEY (partner_id) REFERENCES partner (id) NOT VALID;
ALTER TABLE notification_outbox ADD CONSTRAINT notification_outbox_device_id_fkey
    FOREIGN KEY (device_id) REFERENCES notification_device (id) ON DELETE CASCADE NOT VALID;
ALTER TABLE home_banner ADD CONSTRAINT home_banner_campaign_id_fkey
    FOREIGN KEY (campaign_id) REFERENCES mkt_campaign (id) NOT VALID;
ALTER TABLE mkt_promo_redemption ADD CONSTRAINT mkt_promo_redemption_order_id_fkey
    FOREIGN KEY (order_id) REFERENCES booking_request (id) NOT VALID;
ALTER TABLE partner_member ADD CONSTRAINT partner_member_specialist_id_fkey
    FOREIGN KEY (specialist_id) REFERENCES specialist (id) NOT VALID;
ALTER TABLE support_request ADD CONSTRAINT support_request_booking_id_fkey
    FOREIGN KEY (booking_id) REFERENCES booking_request (id) NOT VALID;
ALTER TABLE thread_photo ADD CONSTRAINT thread_photo_dispute_id_fkey
    FOREIGN KEY (dispute_id) REFERENCES dispute (id) NOT VALID;
ALTER TABLE thread_photo ADD CONSTRAINT thread_photo_dispute_message_id_fkey
    FOREIGN KEY (dispute_message_id) REFERENCES dispute_message (id) NOT VALID;
DROP TRIGGER notification_device_purge ON notification_device;
DROP FUNCTION notification_device_purge_deliveries();
COMMIT;

-- Separate step: VALIDATE only takes SHARE UPDATE EXCLUSIVE, so writes continue.
ALTER TABLE business_application VALIDATE CONSTRAINT business_application_partner_id_fkey;
ALTER TABLE notification_outbox VALIDATE CONSTRAINT notification_outbox_device_id_fkey;
ALTER TABLE home_banner VALIDATE CONSTRAINT home_banner_campaign_id_fkey;
ALTER TABLE mkt_promo_redemption VALIDATE CONSTRAINT mkt_promo_redemption_order_id_fkey;
ALTER TABLE partner_member VALIDATE CONSTRAINT partner_member_specialist_id_fkey;
ALTER TABLE support_request VALIDATE CONSTRAINT support_request_booking_id_fkey;
ALTER TABLE thread_photo VALIDATE CONSTRAINT thread_photo_dispute_id_fkey;
ALTER TABLE thread_photo VALIDATE CONSTRAINT thread_photo_dispute_message_id_fkey;
