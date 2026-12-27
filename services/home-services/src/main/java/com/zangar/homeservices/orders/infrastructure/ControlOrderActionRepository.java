package com.zangar.homeservices.orders.infrastructure;

import com.zangar.homeservices.orders.application.ControlOrderDtos.Result;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The idempotency ledger of operator actions and the order row they lock. */
@Repository
public class ControlOrderActionRepository {
    private final JdbcClient jdbc;

    ControlOrderActionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record Ledger(String action, String hash, UUID booking) {}

    /** Serialises the operator actions of one order; empty when there is no such order. */
    public Optional<UUID> lockOrder(UUID id) {
        return jdbc.sql("SELECT id FROM booking_request WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional();
    }

    /** Claims the key inside the action transaction; false when it is already used. */
    public boolean claim(String actor, String idemKey, UUID id, String action, String hash, String reason) {
        return jdbc.sql("""
                INSERT INTO control_order_action (actor_subject, idempotency_key, booking_id, action, request_hash, reason)
                VALUES (:a, :k, :b, :act, :h, :r) ON CONFLICT DO NOTHING""")
                .param("a", actor).param("k", idemKey).param("b", id).param("act", action).param("h", hash).param("r", reason).update() == 1;
    }

    public Ledger ledger(String actor, String idemKey) {
        return jdbc.sql("SELECT action, request_hash, booking_id FROM control_order_action WHERE actor_subject = :a AND idempotency_key = :k")
                .param("a", actor).param("k", idemKey).query((rs, i) -> new Ledger(rs.getString(1), rs.getString(2), rs.getObject(3, UUID.class))).single();
    }

    public Optional<Result> result(UUID id, String action, boolean replayed) {
        return jdbc.sql("SELECT status, slot_start FROM booking_request WHERE id = :id").param("id", id)
                .query((rs, i) -> new Result(id, action, rs.getString(1), WireTime.iso(rs.getObject(2, OffsetDateTime.class)), replayed)).optional();
    }
}
