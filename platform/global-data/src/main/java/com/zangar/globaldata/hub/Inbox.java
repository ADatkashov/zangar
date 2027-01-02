package com.zangar.globaldata.hub;

import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Duration;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionOperations;

/** Applies domain events once each, one transaction per event, so one bad event never blocks the others. */
public final class Inbox {
    private static final Logger log = LoggerFactory.getLogger(Inbox.class);
    private final JdbcTemplate jdbc;
    private final TransactionOperations transaction;
    private final Map<String, InboundHandler> handlers;
    private final MeterRegistry meters;

    public Inbox(JdbcTemplate jdbc, TransactionOperations transaction, List<InboundHandler> handlers,
            MeterRegistry meters) {
        this.jdbc = jdbc;
        this.transaction = transaction;
        this.handlers = handlers.stream()
                .collect(Collectors.toUnmodifiableMap(InboundHandler::type, Function.identity()));
        this.meters = meters;
    }

    /** {@code source} comes from the sender's credentials, never from the request body. */
    public Delivery.Result receive(String source, Envelope event) {
        InboundHandler handler = handlers.get(event.type());
        Delivery.Result result = apply(source, event, handler);
        // Tags are bounded: an unregistered type name is chosen by the sender.
        meters.counter("zangar.global.inbound", "source", source,
                "type", handler == null ? "unknown" : handler.type(),
                "result", result.status().name().toLowerCase(Locale.ROOT)).increment();
        return result;
    }

    private Delivery.Result apply(String source, Envelope event, InboundHandler handler) {
        if (!source.equals(event.source())) {
            return Delivery.Result.rejected(event.eventId(), "source_mismatch", false);
        }
        if (handler == null) {
            return Delivery.Result.rejected(event.eventId(), "unknown_type", true);
        }
        if (!handler.sources().contains(source)) {
            return Delivery.Result.rejected(event.eventId(), "source_not_allowed", false);
        }
        if (event.schemaVersion() > handler.maxSchemaVersion()) {
            return Delivery.Result.rejected(event.eventId(), "unsupported_version", true);
        }
        try {
            return transaction.execute(tx -> once(source, event, handler));
        } catch (InboundHandler.Rejected e) {
            return Delivery.Result.rejected(event.eventId(), e.code(), e.retryable());
        } catch (RuntimeException e) {
            log.warn("global inbox handler failed for {}: {}", event, e.getClass().getSimpleName());
            return Delivery.Result.rejected(event.eventId(), "handler_error", true);
        }
    }

    private Delivery.Result once(String source, Envelope event, InboundHandler handler) {
        String digest = Json.digest(event);
        if (jdbc.update("INSERT INTO global_inbox (source, event_id, payload_hash) VALUES (?, ?, ?) "
                + "ON CONFLICT DO NOTHING", source, event.eventId(), digest) == 0) {
            String seen = jdbc.queryForObject("SELECT payload_hash FROM global_inbox WHERE source = ? AND "
                    + "event_id = ?", String.class, source, event.eventId());
            return digest.equals(seen) ? Delivery.Result.of(event.eventId(), Delivery.Status.DUPLICATE)
                    : Delivery.Result.rejected(event.eventId(), "event_id_reused", false);
        }
        if (handler.ordering() == InboundHandler.Ordering.STATE && jdbc.update("""
                INSERT INTO global_source_version AS v (source, aggregate_type, aggregate_id, version)
                VALUES (?, ?, ?, ?) ON CONFLICT (source, aggregate_type, aggregate_id)
                DO UPDATE SET version = excluded.version WHERE v.version < excluded.version""",
                source, event.aggregateType(), event.aggregateId(), event.version()) == 0) {
            return Delivery.Result.of(event.eventId(), Delivery.Status.STALE);
        }
        handler.handle(event);
        return Delivery.Result.of(event.eventId(), Delivery.Status.APPLIED);
    }

    /** Retention of the marks; must exceed the longest time a sender may still retry or requeue an event. */
    public int purge(Duration olderThan) {
        return jdbc.update("DELETE FROM global_inbox WHERE received_at < clock_timestamp() "
                + "- ? * interval '1 second'", olderThan.toSeconds());
    }
}
