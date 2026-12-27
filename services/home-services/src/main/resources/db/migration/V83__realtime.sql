-- Realtime signals (ADR-021). Every row says "something changed, re-read it over REST": no personal data beyond the
-- subject and tenant keys needed to decide who may see it, never names, addresses, phones or message text.
-- Rows are written by triggers inside the business transaction, so a signal exists exactly when the change committed;
-- pg_notify is delivered by PostgreSQL only after that commit, to every service instance that listens.
CREATE TABLE realtime_event (
    id                   bigserial PRIMARY KEY,
    -- Writing transaction. Replay reads "tx >= the oldest transaction still running at the previous read": a row that
    -- committed late is still returned, which an id cursor cannot guarantee.
    tx                   xid8        NOT NULL DEFAULT pg_current_xact_id(),
    topic                text        NOT NULL CHECK (topic IN
                             ('order', 'chat', 'availability', 'location', 'payment', 'review', 'application', 'membership', 'notification')),
    action               text        NOT NULL CHECK (length(action) BETWEEN 1 AND 40),
    booking_id           uuid,
    target_id            uuid,
    client_subject       text,
    partner_id           uuid,
    specialist_id        uuid,
    former_specialist_id uuid,
    direct_subject       text,
    direct_apps          text,
    control_permission   text,
    created_at           timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX realtime_event_tx ON realtime_event (tx);
CREATE INDEX realtime_event_created ON realtime_event (created_at);

CREATE FUNCTION realtime_emit(p_topic text, p_action text, p_booking uuid, p_target uuid, p_client text, p_partner uuid,
                              p_specialist uuid, p_former uuid, p_subject text, p_apps text, p_control text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO realtime_event (topic, action, booking_id, target_id, client_subject, partner_id, specialist_id,
                                former_specialist_id, direct_subject, direct_apps, control_permission)
    VALUES (p_topic, left(p_action, 40), p_booking, p_target, p_client, p_partner, p_specialist, p_former, p_subject, p_apps, p_control);
    -- Identical payloads of one transaction are folded by PostgreSQL: listeners get one wake-up per commit.
    PERFORM pg_notify('zangar_realtime', '');
END;
$$;

-- Signal about one order, addressed to its client, company, specialist and Control.
CREATE FUNCTION realtime_order(p_topic text, p_action text, p_booking uuid, p_target uuid, p_control text, p_former uuid DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE b record;
BEGIN
    SELECT consumer_subject, partner_id, specialist_id INTO b FROM booking_request WHERE id = p_booking;
    IF FOUND THEN
        PERFORM realtime_emit(p_topic, p_action, p_booking, p_target, b.consumer_subject, b.partner_id, b.specialist_id,
                              p_former, NULL, NULL, p_control);
    END IF;
END;
$$;

-- Location of the specialist on the way to one order. Latest point only (no track is kept) and only while en_route.
CREATE TABLE specialist_location (
    booking_id    uuid             PRIMARY KEY REFERENCES booking_request (id),
    specialist_id uuid             NOT NULL REFERENCES specialist (id),
    latitude      double precision NOT NULL CHECK (latitude BETWEEN -90 AND 90),
    longitude     double precision NOT NULL CHECK (longitude BETWEEN -180 AND 180),
    accuracy_m    integer          CHECK (accuracy_m BETWEEN 0 AND 100000),
    recorded_at   timestamptz      NOT NULL DEFAULT clock_timestamp()
);

CREATE FUNCTION realtime_on_change() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r record;
BEGIN
    CASE TG_TABLE_NAME
    WHEN 'booking_event' THEN
        PERFORM realtime_order('order', NEW.action, NEW.booking_id, NULL, 'ORDERS_READ');
    WHEN 'booking_request' THEN
        -- Sharing ends with the trip itself, whoever ended it.
        IF NEW.status <> 'en_route' OR NEW.specialist_id IS DISTINCT FROM OLD.specialist_id THEN
            DELETE FROM specialist_location WHERE booking_id = NEW.id;
        END IF;
        IF NEW.specialist_id IS DISTINCT FROM OLD.specialist_id THEN
            PERFORM realtime_order('order', 'assignment', NEW.id, NULL, 'ORDERS_READ', OLD.specialist_id);
        ELSIF NEW.status IS DISTINCT FROM OLD.status OR NEW.slot_start IS DISTINCT FROM OLD.slot_start THEN
            PERFORM realtime_order('order', 'changed', NEW.id, NULL, 'ORDERS_READ');
        END IF;
    WHEN 'dispute_message' THEN
        SELECT booking_id INTO r FROM dispute WHERE id = NEW.dispute_id;
        PERFORM realtime_order('chat', 'dispute_message', r.booking_id, NEW.dispute_id, 'DISPUTES_RESOLVE');
    WHEN 'support_request', 'support_message' THEN
        IF TG_TABLE_NAME = 'support_request' THEN
            SELECT NEW.id AS id, NEW.owner_subject AS owner, NEW.booking_id AS booking INTO r;
        ELSE
            SELECT id, owner_subject AS owner, booking_id AS booking INTO r FROM support_request WHERE id = NEW.support_id;
        END IF;
        PERFORM realtime_emit('chat', TG_TABLE_NAME, r.booking, r.id, NULL, NULL, NULL, NULL, r.owner, 'client,pro', 'ANY');
    WHEN 'payment_intent' THEN
        PERFORM realtime_order('payment', NEW.status, NEW.order_id, NEW.id, 'ORDERS_READ');
    WHEN 'payment_return' THEN
        SELECT order_id INTO r FROM payment_intent WHERE id = NEW.intent_id;
        PERFORM realtime_order('payment', 'return_' || NEW.state, r.order_id, NEW.intent_id, 'ORDERS_READ');
    WHEN 'review' THEN
        PERFORM realtime_order('review', 'review', NEW.booking_id, NEW.id, 'ORDERS_READ');
    WHEN 'review_reply', 'review_complaint' THEN
        SELECT booking_id INTO r FROM review WHERE id = NEW.review_id;
        PERFORM realtime_order('review', TG_TABLE_NAME, r.booking_id, NEW.review_id, 'ORDERS_READ');
    WHEN 'booking_control_note' THEN
        PERFORM realtime_emit('order', 'note', NEW.booking_id, NEW.id, NULL, NULL, NULL, NULL, NULL, NULL, 'ORDERS_READ');
    WHEN 'booking_call_session' THEN
        PERFORM realtime_order('order', 'call', NEW.booking_id, NEW.id, NULL);
    WHEN 'specialist' THEN
        PERFORM realtime_emit('availability', 'specialist', NULL, NEW.id, NULL, NEW.partner_id, NEW.id, NULL, NULL, NULL, 'ANY');
    WHEN 'partner_schedule' THEN
        IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
        PERFORM realtime_emit('availability', 'schedule', NULL, r.partner_id, NULL, r.partner_id, NULL, NULL, NULL, NULL, 'ANY');
    WHEN 'specialist_schedule' THEN
        IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
        PERFORM realtime_emit('availability', 'schedule', NULL, r.specialist_id, NULL,
                              (SELECT partner_id FROM specialist WHERE id = r.specialist_id), r.specialist_id, NULL, NULL, NULL, 'ANY');
    WHEN 'business_application_event' THEN
        SELECT subject INTO r FROM business_application WHERE id = NEW.application_id;
        PERFORM realtime_emit('application', lower(NEW.status), NULL, NEW.application_id, NULL, NULL, NULL, NULL,
                              r.subject, 'business', 'ANY');
    WHEN 'partner_member' THEN
        PERFORM realtime_emit('membership', 'member', NULL, NULL, NULL, NEW.partner_id, NULL, NULL, NEW.subject, 'business', 'ANY');
    WHEN 'notification_cursor', 'notification_seen' THEN
        PERFORM realtime_emit('notification', 'read', NULL, NULL, NULL, NULL, NULL, NULL, NEW.subject, NEW.app, NULL);
    WHEN 'specialist_location' THEN
        IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
        PERFORM realtime_order('location', CASE WHEN TG_OP = 'DELETE' THEN 'stopped' ELSE 'moved' END,
                               r.booking_id, NULL, 'ORDERS_READ');
    END CASE;
    RETURN NULL;
END;
$$;

CREATE TRIGGER realtime_booking_event AFTER INSERT ON booking_event FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_booking AFTER UPDATE OF status, specialist_id, slot_start ON booking_request FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status OR OLD.specialist_id IS DISTINCT FROM NEW.specialist_id
          OR OLD.slot_start IS DISTINCT FROM NEW.slot_start)
    EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_dispute_message AFTER INSERT ON dispute_message FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_support_message AFTER INSERT ON support_message FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_support_request AFTER INSERT OR UPDATE ON support_request FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_payment AFTER INSERT OR UPDATE ON payment_intent FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_payment_return AFTER INSERT OR UPDATE ON payment_return FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_review AFTER INSERT OR UPDATE ON review FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_review_reply AFTER INSERT ON review_reply FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_review_complaint AFTER INSERT OR UPDATE ON review_complaint FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_control_note AFTER INSERT ON booking_control_note FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_call AFTER INSERT ON booking_call_session FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_specialist AFTER INSERT OR UPDATE ON specialist FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_partner_schedule AFTER INSERT OR UPDATE OR DELETE ON partner_schedule FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_specialist_schedule AFTER INSERT OR UPDATE OR DELETE ON specialist_schedule FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_application AFTER INSERT ON business_application_event FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_member AFTER INSERT OR UPDATE ON partner_member FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_read_cursor AFTER INSERT OR UPDATE ON notification_cursor FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_read_one AFTER INSERT ON notification_seen FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
CREATE TRIGGER realtime_location AFTER INSERT OR UPDATE OR DELETE ON specialist_location FOR EACH ROW EXECUTE FUNCTION realtime_on_change();
