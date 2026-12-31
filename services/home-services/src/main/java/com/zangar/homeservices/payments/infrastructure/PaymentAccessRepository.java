package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Record ownership checks of the payment use cases. Another company's record answers 404. */
@Repository
public class PaymentAccessRepository {
    private final JdbcClient jdbc;

    public PaymentAccessRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void partnerOrder(UUID partner, UUID orderId) {
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :o AND partner_id = :p").param("o", orderId).param("p", partner)
                .query(Integer.class).optional().orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }

    public void partnerIntent(UUID partner, UUID intentId) {
        jdbc.sql("SELECT 1 FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id WHERE pi.id = :i AND b.partner_id = :p")
                .param("i", intentId).param("p", partner).query(Integer.class).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    public record Specialist(UUID id, boolean collector) {}

    /** The caller as an active specialist assigned to this job, and whether the owner lets them take money. */
    public Specialist assigned(String subject, UUID jobId) {
        record Row(UUID id, UUID partner, boolean active, boolean restricted) {}
        Row me = jdbc.sql("SELECT id, partner_id, active, restricted FROM specialist WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new Row(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getBoolean(3), rs.getBoolean(4))).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        // the same answers as every other Pro endpoint, so the app can say why
        if (!me.active()) throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        if (me.restricted()) throw new ApiException(HttpStatus.FORBIDDEN, "account_restricted", "The specialist account is temporarily restricted");
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :o AND specialist_id = :s AND partner_id = :p")
                .param("o", jobId).param("s", me.id()).param("p", me.partner()).query(Integer.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
        boolean collector = jdbc.sql("SELECT count(*) FROM payment_collector WHERE specialist_id = :s AND partner_id = :p")
                .param("s", me.id()).param("p", me.partner()).query(Long.class).single() > 0;
        return new Specialist(me.id(), collector);
    }
}
