package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.DirectPaymentViews.HistoryEntry;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.infrastructure.SqlTimes.iso;

/** The append-only payment history, and the booking events that drive timelines and notifications. */
@Repository
public class PaymentEventRepository {
    private final JdbcClient jdbc;

    public PaymentEventRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void event(UUID intentId, String type, String payload) {
        event(intentId, type, payload, null);
    }

    /** {@code clock_timestamp} keeps several events of one transaction in the order they happened. */
    public void event(UUID intentId, String type, String payload, String providerEventId) {
        jdbc.sql("INSERT INTO payment_event(id, intent_id, type, payload, provider_event_id, created_at)"
                        + " VALUES (:id, :intent, :type, CAST(:payload AS jsonb), :eventId, clock_timestamp())")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("type", type).param("payload", payload)
                .param("eventId", providerEventId).update();
    }

    public void directEvent(UUID intentId, String type, String actorRole, String actor, int amountTenge, String method, String reason) {
        jdbc.sql("""
                        INSERT INTO payment_event(id, intent_id, type, payload, created_at)
                        VALUES (:id, :intent, :type, jsonb_strip_nulls(jsonb_build_object('provider', 'direct',
                                'actorRole', CAST(:role AS text), 'actor', CAST(:actor AS text), 'amountTenge', CAST(:amount AS integer),
                                'method', CAST(:method AS text), 'reason', CAST(:reason AS text))), clock_timestamp())
                        """)
                .param("id", UUID.randomUUID()).param("intent", intentId).param("type", type).param("role", actorRole)
                .param("actor", actor).param("amount", amountTenge).param("method", method).param("reason", reason).update();
    }

    /** {@code requested} is the amount the caller asked for (null = everything), kept to detect a reused key. */
    public void refunded(UUID intentId, UUID key, String provider, int amount, Integer requested, String actor, String reason,
                         UUID disputeId) {
        jdbc.sql("""
                INSERT INTO payment_event(id, intent_id, type, refund_key, payload)
                VALUES (:id, :intent, 'payment.refunded', :key,
                        jsonb_strip_nulls(jsonb_build_object('reason', CAST(:reason AS text), 'disputeId', CAST(:dispute AS text)))
                        || jsonb_build_object('provider', CAST(:provider AS text), 'amountTenge', CAST(:amount AS integer),
                                           'requested', CAST(:requested AS integer), 'actor', CAST(:actor AS text)))
                """).param("id", UUID.randomUUID()).param("intent", intentId).param("key", key)
                .param("provider", provider).param("amount", amount).param("requested", requested)
                .param("actor", actor).param("reason", reason).param("dispute", disputeId == null ? null : disputeId.toString()).update();
    }

    /** The requested amount of an earlier refund with this key (-1 = everything), if any. */
    public Optional<Integer> priorRefundRequest(UUID intentId, UUID key) {
        return jdbc.sql("""
                    SELECT coalesce((payload->>'requested')::integer, -1)
                    FROM payment_event WHERE intent_id = :id AND refund_key = :key
                    """).param("id", intentId).param("key", key).query(Integer.class).optional();
    }

    /** Empty for a new provider event id; otherwise whether it repeats the same intent, type and payload. */
    public Optional<Boolean> repeatsProviderEvent(String eventId, UUID intentId, String type, String rawBody) {
        return jdbc.sql("""
                SELECT intent_id=:id AND type=:type AND payload=CAST(:body AS jsonb)
                FROM payment_event WHERE provider_event_id=:e
                """).param("id",intentId).param("type",type).param("body",rawBody)
                .param("e",eventId).query(Boolean.class).optional();
    }

    /** Public history of one payment: roles only, never who the person is. */
    public List<HistoryEntry> history(UUID intentId) {
        return jdbc.sql("""
                        SELECT type, created_at, payload->>'actorRole' AS role, (payload->>'amountTenge')::integer AS amount,
                               payload->>'reason' AS reason
                        FROM payment_event WHERE intent_id = :i AND provider_event_id IS NULL ORDER BY created_at, id
                        """)
                .param("i", intentId)
                .query((rs, n) -> new HistoryEntry(rs.getString("type"), iso(rs, "created_at"),
                        rs.getString("role"), (Integer) rs.getObject("amount"), rs.getString("reason")))
                .list();
    }

    /** Timeline and notifications follow booking events; the order itself stays completed. */
    public void bookingEvent(UUID orderId, String role, String subject, String action) {
        jdbc.sql("""
                        INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status)
                        VALUES (:b, :r, :s, :a, 'completed', 'completed')
                        """)
                .param("b", orderId).param("r", role).param("s", subject).param("a", action).update();
    }
}
