package com.zangar.homeservices.support.infrastructure;

import com.zangar.homeservices.shared.Shards;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The specialist behind a support call, the job it is about and the audit event on that job. */
@Repository
public class ProSupportRepository {
    private final JdbcClient jdbc;

    private final Shards shards;

    ProSupportRepository(JdbcClient jdbc, Shards shards) {
        this.jdbc = jdbc;
        this.shards = shards;
    }

    /**
     * Where the job is. On another shard than the support request the two are written separately: the event is the
     * last statement before the request commits, so a failure there still leaves neither.
     */
    private JdbcClient home(UUID bookingId) {
        if (!shards.several()) {
            return jdbc;
        }
        return shards.find("SELECT 1 FROM booking_request WHERE id = ?", bookingId)
                .filter(code -> !code.equals(shards.primary()))
                .map(code -> JdbcClient.create(shards.router().sideDataSource(code))).orElse(jdbc);
    }

    /** Specialist id and whether it is active. */
    public Optional<Map.Entry<UUID, Boolean>> specialist(String subject) {
        // The specialist row lives on the shard of the company's city; support requests are read on the primary.
        JdbcClient home = !shards.several() ? jdbc
                : shards.find("SELECT 1 FROM specialist WHERE subject = ?", subject)
                        .map(code -> JdbcClient.create(shards.router().sideDataSource(code))).orElse(jdbc);
        return home.sql("SELECT id, active FROM specialist WHERE subject = :s").param("s", subject)
                .query((rs, n) -> Map.entry(rs.getObject(1, UUID.class), rs.getBoolean(2))).optional();
    }

    /** Locks the job row; empty when it is not this specialist's job. */
    public Optional<String> lockJobStatus(UUID specialistId, UUID bookingId) {
        return home(bookingId).sql("SELECT status FROM booking_request WHERE id = :b AND specialist_id = :s FOR UPDATE")
                .param("b", bookingId).param("s", specialistId).query(String.class).optional();
    }

    public void recordRescheduleRequest(UUID bookingId, String owner, String status, String requestedSlot) {
        home(bookingId).sql("INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status, detail) VALUES (:b, 'pro', :o, 'reschedule_requested', :st, :st, :d)")
                .param("b", bookingId).param("o", owner).param("st", status).param("d", requestedSlot).update();
    }

    public void recordProblemReport(UUID bookingId, String owner, String status, String reason) {
        home(bookingId).sql("INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status, detail) VALUES (:b, 'pro', :o, 'problem_reported', :st, :st, :d)")
                .param("b", bookingId).param("o", owner).param("st", status).param("d", reason).update();
    }
}
