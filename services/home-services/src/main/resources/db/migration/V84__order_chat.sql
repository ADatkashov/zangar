-- Private chat between the client of an order and its assigned specialist (ADR-022).
CREATE TABLE order_chat_message (
    id                uuid PRIMARY KEY,
    -- Chosen by the sender; a retry after a lost answer finds the stored message instead of sending twice.
    client_message_id uuid        NOT NULL,
    -- Order inside a chat: writers lock the order row first, so sequence order is commit order.
    seq               bigserial   NOT NULL UNIQUE,
    booking_id        uuid        NOT NULL REFERENCES booking_request (id),
    -- The specialist the conversation was held with: a replacement never reads the previous one's messages.
    specialist_id     uuid        NOT NULL REFERENCES specialist (id),
    author_role       text        NOT NULL CHECK (author_role IN ('consumer', 'specialist')),
    author_subject    text        NOT NULL CHECK (length(author_subject) BETWEEN 1 AND 128),
    body              text        NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 1000),
    created_at        timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (booking_id, author_subject, client_message_id)
);
CREATE INDEX idx_order_chat_message_thread ON order_chat_message (booking_id, seq);
CREATE INDEX idx_order_chat_message_rate ON order_chat_message (booking_id, author_subject, created_at);

-- How far each participant's app has received and its user has read.
CREATE TABLE order_chat_receipt (
    booking_id    uuid   NOT NULL REFERENCES booking_request (id),
    subject       text   NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    reader_role   text   NOT NULL CHECK (reader_role IN ('consumer', 'specialist')),
    delivered_seq bigint NOT NULL,
    read_seq      bigint NOT NULL CHECK (read_seq <= delivered_seq),
    updated_at    timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (booking_id, subject)
);

-- Signals go to the two participants only: no company and no Control routing keys, never the text (ADR-021).
CREATE FUNCTION realtime_chat(p_action text, p_booking uuid, p_target uuid, p_specialist uuid, p_former uuid)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE consumer text;
BEGIN
    SELECT consumer_subject INTO consumer FROM booking_request WHERE id = p_booking;
    IF FOUND THEN
        PERFORM realtime_emit('chat', p_action, p_booking, p_target, consumer, NULL, p_specialist, p_former, NULL, NULL, NULL);
    END IF;
END;
$$;

CREATE FUNCTION realtime_order_chat() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_TABLE_NAME = 'order_chat_message' THEN
        PERFORM realtime_chat('message_created', NEW.booking_id, NEW.id, NEW.specialist_id, NULL);
    ELSIF TG_TABLE_NAME = 'order_chat_receipt' THEN
        PERFORM realtime_chat(
            CASE WHEN TG_OP = 'INSERT' THEN CASE WHEN NEW.read_seq > 0 THEN 'message_read' ELSE 'message_delivered' END
                 WHEN NEW.read_seq > OLD.read_seq THEN 'message_read' ELSE 'message_delivered' END,
            NEW.booking_id, NULL, (SELECT specialist_id FROM booking_request WHERE id = NEW.booking_id), NULL);
    ELSE
        IF OLD.specialist_id IS NOT NULL AND NEW.specialist_id IS DISTINCT FROM OLD.specialist_id THEN
            PERFORM realtime_chat('chat_access_revoked', NEW.id, NULL, NULL, OLD.specialist_id);
        END IF;
        IF OLD.status IN ('assigned', 'accepted', 'en_route', 'arrived', 'in_progress')
           AND NEW.status NOT IN ('assigned', 'accepted', 'en_route', 'arrived', 'in_progress') THEN
            PERFORM realtime_chat('chat_closed', NEW.id, NULL, NEW.specialist_id, NULL);
        END IF;
    END IF;
    RETURN NULL;
END;
$$;
CREATE TRIGGER realtime_order_chat_message AFTER INSERT ON order_chat_message FOR EACH ROW EXECUTE FUNCTION realtime_order_chat();
CREATE TRIGGER realtime_order_chat_receipt AFTER INSERT OR UPDATE ON order_chat_receipt FOR EACH ROW EXECUTE FUNCTION realtime_order_chat();
CREATE TRIGGER realtime_order_chat_access AFTER UPDATE OF status, specialist_id ON booking_request FOR EACH ROW
    EXECUTE FUNCTION realtime_order_chat();

-- Push only to the other side of the conversation, never with the text.
CREATE FUNCTION enqueue_order_chat_push() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO notification_outbox(event_key,action,booking_id,target_id,device_id,subject,app)
    SELECT 'order_chat_message:' || NEW.id, 'order_message', NEW.booking_id, NULL, d.id, d.subject, d.app
    FROM notification_device d
    JOIN booking_request b ON b.id = NEW.booking_id
    LEFT JOIN notification_preference p ON p.subject = d.subject AND p.app = d.app
    WHERE coalesce(p.push_enabled,true) AND (
        (NEW.author_role = 'specialist' AND d.app = 'client' AND d.subject = b.consumer_subject)
        OR (NEW.author_role = 'consumer' AND d.app = 'pro' AND EXISTS (SELECT FROM specialist s
              WHERE s.id = NEW.specialist_id AND s.active AND NOT s.restricted AND s.subject = d.subject))
    ) ON CONFLICT DO NOTHING;
    RETURN NEW;
END;
$$;
CREATE TRIGGER push_order_chat AFTER INSERT ON order_chat_message FOR EACH ROW EXECUTE FUNCTION enqueue_order_chat_push();

-- Control reads a chat only inside a dispute or support case, and every read is audited.
ALTER TABLE control_audit_log DROP CONSTRAINT control_audit_log_target_type_check;
ALTER TABLE control_audit_log ADD CONSTRAINT control_audit_log_target_type_check CHECK (target_type IN ('operator', 'client', 'order'));
