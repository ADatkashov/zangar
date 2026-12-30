package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.web.ApiException;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * The two consumer rules that one database enforces by itself: no overlapping live appointments, and one appointment
 * per idempotency key. Across shards they are checked here, under a per-consumer lock held until the writing
 * transaction ends. Every shard must answer, so booking and rescheduling stop while any shard is down.
 */
@Component
public class ConsumerCalendar {
    private static final String OWNED = " AND NOT coalesce(city_id = ANY(CAST(? AS uuid[])), false)";
    private static final String OVERLAP = "SELECT count(*) FROM appointment_request WHERE consumer_subject = ? "
            + "AND status IN ('pending', 'confirmed', 'assigned', 'accepted', 'in_progress') "
            + "AND tstzrange(slot_start, slot_end) && tstzrange(?, ?)" + OWNED;
    private static final String SAME_KEY =
            "SELECT count(*) FROM appointment_request WHERE consumer_subject = ? AND idempotency_key = ?" + OWNED;

    private static final String LIVE = "SELECT count(*) FROM appointment_request WHERE consumer_subject = ? "
            + "AND status IN ('pending', 'confirmed', 'assigned', 'accepted', 'in_progress') AND slot_end > ?" + OWNED;

    private final Shards shards;
    private final JdbcClient jdbc;

    ConsumerCalendar(Shards shards, JdbcClient jdbc) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    /** Before a new appointment is inserted into the current shard. */
    public void claimNew(String consumer, String idempotencyKey, Instant start, Instant end) {
        if (!shards.several()) {
            return;
        }
        claim(consumer, start, end);
        for (String code : others()) {
            if (count(code, SAME_KEY, consumer, idempotencyKey, shards.elsewhere(code)) > 0) {
                throw new ApiException(HttpStatus.CONFLICT, "idempotency_conflict",
                        "The same request is already being processed");
            }
        }
    }

    /** After {@link #claimNew}: the live visits of the consumer on all shards together stay below the limit. */
    public void requireBelowAcrossShards(String consumer, Instant now, int limit) {
        if (!shards.several()) {
            return;
        }
        long live = 0;
        for (String code : shards.codes()) {
            live += count(code, LIVE, consumer, now.atOffset(ZoneOffset.UTC), shards.elsewhere(code));
        }
        if (live >= limit) {
            throw new ApiException(HttpStatus.CONFLICT, "booking_limit_reached", "Too many upcoming bookings");
        }
    }

    /** Before an appointment of the current shard takes a new time. */
    public void claimMove(UUID appointment, Instant start, Instant end) {
        if (!shards.several()) {
            return;
        }
        claim(jdbc.sql("SELECT consumer_subject FROM appointment_request WHERE id = ?").param(appointment)
                .query(String.class).single(), start, end);
    }

    private void claim(String consumer, Instant start, Instant end) {
        // Its own key: it is held on a second connection while SlotRepository.lockConsumer holds "beauty.consumer." in
        // the order's transaction, and on the same database one name for both would wait for itself.
        shards.lockUntilCompletion("beauty.consumer.shards." + consumer);
        for (String code : others()) {
            if (count(code, OVERLAP, consumer, start.atOffset(ZoneOffset.UTC), end.atOffset(ZoneOffset.UTC),
                    shards.elsewhere(code)) > 0) {
                throw new ApiException(HttpStatus.CONFLICT, "consumer_time_conflict",
                        "You already have a booking at this time");
            }
        }
    }

    private java.util.List<String> others() {
        String own = shards.current();
        return shards.codes().stream().filter(code -> !code.equals(own)).toList();
    }

    private long count(String code, String sql, Object... params) {
        return shards.client(code).sql(sql).params(params).query(Long.class).single();
    }
}
