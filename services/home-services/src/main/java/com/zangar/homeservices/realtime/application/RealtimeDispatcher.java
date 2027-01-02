package com.zangar.homeservices.realtime.application;

import com.zangar.homeservices.realtime.domain.RealtimeEvent;
import com.zangar.homeservices.shared.EveryShard;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.realtime.infrastructure.PostgresSignalListener;
import com.zangar.homeservices.realtime.infrastructure.RealtimeEventRepository;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Timer;
import java.time.Clock;
import java.time.Duration;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Reads committed events and tells this instance's sessions. Every instance does the same from the shared table, so it
 * does not matter which instance served the change, and no broker sits between them.
 */
@Component
// Web processes only: its schedule would otherwise keep the one-shot migration job alive.
@ConditionalOnWebApplication
public class RealtimeDispatcher {
    private static final Logger log = LoggerFactory.getLogger(RealtimeDispatcher.class);
    private static final int BATCH = 5000;

    private final RealtimeEventRepository events;
    private final RealtimeSessions sessions;
    private final PostgresSignalListener listener;
    private final ObjectProvider<SignalSink> sink;
    private final RealtimeProperties properties;
    private final MeterRegistry meters;
    private final Clock clock;
    private final Shards shards;
    /** One position per shard (the single key null without several): transaction numbers are per database. */
    private final Map<String, Position> positions = new HashMap<>();

    private static final class Position {
        /** Events already handled whose transaction is not yet behind the cursor: id to tx. */
        private final Map<Long, Long> handled = new HashMap<>();
        private Long cursor;
    }

    RealtimeDispatcher(RealtimeEventRepository events, RealtimeSessions sessions, PostgresSignalListener listener,
                       ObjectProvider<SignalSink> sink, RealtimeProperties properties, MeterRegistry meters, Clock clock,
                       Shards shards) {
        this.shards = shards;
        this.events = events;
        this.sessions = sessions;
        this.listener = listener;
        this.sink = sink;
        this.properties = properties;
        this.meters = meters;
        this.clock = clock;
        Gauge.builder("zangar.realtime.listener.up", listener, l -> l.listening() ? 1 : 0).register(meters);
        Gauge.builder("zangar.realtime.listener.reconnects", listener, l -> l.reconnects()).register(meters);
    }

    @EventListener(ApplicationReadyEvent.class)
    void start() {
        listener.start(sessions::anyListening, this::dispatch);
        listenEverywhere();
    }

    /** Fixes the starting point before a session is told it is live, so nothing falls between replay and delivery. */
    public synchronized void begin() {
        shards.everyShard(() -> begin(position()), e -> failed(e, "begin"));
    }

    private Position position() {
        return positions.computeIfAbsent(shards.several() ? shards.current() : null, code -> new Position());
    }

    private void begin(Position position) {
        if (position.cursor == null) position.cursor = events.horizon();
    }

    public synchronized void dispatch() {
        if (!sessions.anyListening()) {
            positions.clear();
            return;
        }
        shards.everyShard(this::dispatchShard, e -> failed(e, "dispatch"));
    }

    private void dispatchShard() {
        Position position = position();
        begin(position);
        long next = events.horizon();
        List<RealtimeEvent> batch = events.since(position.cursor, BATCH);
        meters.summary("zangar.realtime.batch.size").record(batch.size());
        int fresh = 0;
        int sent = 0;
        for (RealtimeEvent event : batch) {
            if (position.handled.put(event.id(), event.tx()) == null) {
                fresh++;
                sent += deliver(event);
            }
        }
        // Counts only: what an operator needs to tell "nothing to send" from "nobody may see it".
        if (fresh > 0) log.info("realtime batch events={} sessions={} sent={} from={} to={}", fresh, sessions.listening().size(), sent, position.cursor, next);
        if (batch.size() < BATCH) {
            position.cursor = next;
            position.handled.values().removeIf(tx -> tx < next);
        }
    }

    private void failed(RuntimeException e, String stage) {
        meters.counter("zangar.realtime.errors", "stage", stage).increment();
        log.warn("realtime {} failed: {}", stage, e.getClass().getSimpleName());
    }

    /** A second shard may appear while the instance runs. */
    private void listenEverywhere() {
        if (shards.several()) {
            shards.codes().stream().filter(code -> !code.equals(shards.primary())).forEach(listener::alsoListen);
        }
    }

    private int deliver(RealtimeEvent event) {
        int sent = 0;
        Timer lag = meters.timer("zangar.realtime.delivery.lag");
        for (RealtimeSession session : sessions.listening()) {
            try {
                if (sessions.currentViewer(session).filter(v -> v.sees(event)).isEmpty()) continue;
                sink.getObject().send(session.id(), session.authentication().getName(), event.signal());
                sent++;
                meters.counter("zangar.realtime.delivered", "topic", event.topic()).increment();
                Duration age = Duration.between(event.occurredAt(), clock.instant());
                Duration elapsed = age.isNegative() ? Duration.ZERO : age;
                lag.record(elapsed);
                if ("location".equals(event.topic())) meters.timer("zangar.realtime.location.lag").record(elapsed);
            } catch (RuntimeException e) {
                // One broken socket must not stop the others; the client replays after it reconnects.
                meters.counter("zangar.realtime.errors", "stage", "send").increment();
                log.warn("realtime send failed: {}", e.getClass().getSimpleName());
            }
        }
        return sent;
    }

    @Scheduled(fixedDelayString = "${zangar.realtime.sweep-interval:PT5S}")
    void sweep() {
        listenEverywhere();
        sessions.sweep();
    }

    @EveryShard
    @Scheduled(initialDelayString = "PT10M", fixedDelayString = "${zangar.realtime.purge-interval:PT1H}")
    void purge() {
        events.purgeOlderThan(properties.retention());
    }
}
