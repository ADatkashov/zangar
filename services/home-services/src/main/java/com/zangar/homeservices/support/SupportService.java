package com.zangar.homeservices.support;

import com.zangar.homeservices.support.SupportController.SupportInput;
import com.zangar.homeservices.support.SupportController.SupportView;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
class SupportService {
    static final int MAX_OPEN_PER_USER = 5;
    private static final String COLS = "id, category, booking_id, message, status, reply, created_at, replied_at";

    record Result(SupportView view, boolean created) {}

    private final JdbcClient jdbc;

    SupportService(JdbcClient jdbc) { this.jdbc = jdbc; }

    private static SupportView map(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new SupportView(rs.getObject("id", UUID.class), rs.getString("category"), rs.getObject("booking_id", UUID.class), rs.getString("message"),
                rs.getString("status"), rs.getString("reply"), rs.getObject("created_at", OffsetDateTime.class), rs.getObject("replied_at", OffsetDateTime.class));
    }

    List<SupportView> mine(String owner) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE owner_subject = :o ORDER BY created_at DESC, id LIMIT 50").param("o", owner).query((rs, n) -> map(rs)).list();
    }

    @Transactional
    Result create(String owner, UUID id, SupportInput in) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext(:o))").param("o", owner).query().singleRow();
        var existing = jdbc.sql("SELECT owner_subject FROM support_request WHERE id = :id").param("id", id).query(String.class).optional();
        if (existing.isPresent()) {
            if (!existing.get().equals(owner)) throw notFound();
            return new Result(get(id), false);
        }
        String message = in.message().strip();
        if (message.length() < 5) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_support_request", "Message is too short");
        if (in.bookingId() != null) {
            // Only the customer's own order may be attached; someone else's id is indistinguishable from a missing one.
            boolean own = jdbc.sql("SELECT count(*) FROM booking_request WHERE id = :b AND consumer_subject = :o").param("b", in.bookingId()).param("o", owner).query(Long.class).single() > 0;
            if (!own) throw new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Order not found");
        }
        long open = jdbc.sql("SELECT count(*) FROM support_request WHERE owner_subject = :o AND status = 'open'").param("o", owner).query(Long.class).single();
        if (open >= MAX_OPEN_PER_USER) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "support_limit", "At most " + MAX_OPEN_PER_USER + " open requests");
        jdbc.sql("INSERT INTO support_request(id, owner_subject, category, booking_id, message) VALUES (:id, :o, :c, :b, :m)")
                .param("id", id).param("o", owner).param("c", in.category()).param("b", in.bookingId()).param("m", message).update();
        return new Result(get(id), true);
    }

    List<SupportView> queue(String status) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE status = :s ORDER BY created_at, id LIMIT 100").param("s", status).query((rs, n) -> map(rs)).list();
    }

    @Transactional
    SupportView reply(UUID id, String text) {
        String reply = text.strip();
        if (reply.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_reply", "Reply is required");
        int n = jdbc.sql("UPDATE support_request SET status = 'answered', reply = :r, replied_at = current_timestamp WHERE id = :id AND status = 'open'").param("id", id).param("r", reply).update();
        if (n == 0) {
            if (jdbc.sql("SELECT count(*) FROM support_request WHERE id = :id").param("id", id).query(Long.class).single() == 0) throw notFound();
            throw new ApiException(HttpStatus.CONFLICT, "already_answered", "Request is already answered");
        }
        return get(id);
    }

    private SupportView get(UUID id) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE id = :id").param("id", id).query((rs, n) -> map(rs)).single();
    }

    private static ApiException notFound() { return new ApiException(HttpStatus.NOT_FOUND, "support_request_not_found", "Request not found"); }
}
