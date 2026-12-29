package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.dbrouting.events.Event;
import com.zangar.dbrouting.events.IdempotentConsumer;
import com.zangar.dbrouting.events.Outbox;
import com.zangar.dbrouting.events.OutboxRelay;
import com.zangar.dbrouting.routing.RouteKey;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class EventsTest {
    private static Cluster cluster;
    private static Cluster.Instance home;
    private static Cluster.Instance beauty;
    private RouteKey source;

    @BeforeAll
    static void start() {
        cluster = Cluster.get();
        home = cluster.instance();
        beauty = cluster.instance();
    }

    @AfterAll
    static void stop() {
        home.close();
        beauty.close();
    }

    @BeforeEach
    void route() {
        source = cluster.newRoute("home-1");
        cluster.shard("home-1").sql().update("DELETE FROM event_outbox");
    }

    private Event append(boolean fail) {
        Event event = new Event(UUID.randomUUID(), "home", source.cityId(), "booking.created", "b1", "{\"n\": 1}");
        home.executor.write(source, () -> {
            new Outbox(home.dataSource).append(event);
            if (fail) {
                throw new IllegalStateException("business failure");
            }
            return null;
        });
        return event;
    }

    private static OutboxRelay relay(OutboxRelay.Publisher publisher, int maxAttempts) {
        return new OutboxRelay(cluster.shard("home-1").admin(), publisher,
                new OutboxRelay.Settings(10, maxAttempts, Duration.ofMillis(200), Duration.ofSeconds(1)));
    }

    private int outbox(String where) {
        return cluster.shard("home-1").sql().queryForObject("SELECT count(*) FROM event_outbox WHERE " + where,
                Integer.class);
    }

    @Test
    void eventCommitsOnlyWithTheBusinessTransaction() {
        assertThatThrownBy(() -> append(true)).hasMessage("business failure");
        assertThat(outbox("true")).isZero();
        assertThatThrownBy(() -> new Outbox(home.dataSource).append(null)).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void crossDatabaseDeliveryAppliesOnceEvenWhenRedelivered() {
        append(false);
        RouteKey destination = cluster.newRoute("beauty-1");
        var consumer = new IdempotentConsumer("projection", beauty.dataSource);
        OutboxRelay.Publisher publish = event -> {
            var copy = new Event(event.id(), "beauty", destination.cityId(), event.type(), event.aggregateId(),
                    event.payload());
            beauty.executor.write(destination, () -> consumer.handle(copy, jdbc -> jdbc.update(
                    "INSERT INTO appointment VALUES (?, ?, 'projected')", UUID.randomUUID(), destination.cityId())));
        };
        // The relay dies after the consumer committed but before marking the row.
        assertThatThrownBy(() -> relay(event -> {
            publish.publish(event);
            throw new AssertionError("relay crash");
        }, 5).drain()).isInstanceOf(AssertionError.class);
        assertThat(outbox("published_at IS NULL")).isOne();

        assertThat(relay(publish, 5).drain()).isOne();
        assertThat(relay(publish, 5).drain()).isZero();
        assertThat(cluster.count("beauty-1", "appointment", destination.cityId())).isOne();
    }

    @Test
    void failingHandlerLeavesNoInboxMark() {
        Event event = new Event(UUID.randomUUID(), "beauty", null, "t", "1", "{}");
        var consumer = new IdempotentConsumer("c", cluster.shard("beauty-1").admin());
        assertThatThrownBy(() -> consumer.handle(event, jdbc -> {
            throw new IllegalStateException("handler");
        })).hasMessage("handler");
        assertThat(consumer.handle(event, jdbc -> { })).isTrue();
        assertThat(consumer.handle(event, jdbc -> { })).isFalse();
    }

    @Test
    void failuresBackOffThenDeadLetterAndCanBeRequeued() throws InterruptedException {
        Event event = append(false);
        OutboxRelay failing = relay(e -> {
            throw new java.io.IOException("down");
        }, 3);
        failing.drain();
        assertThat(outbox("attempts = 1")).isOne();
        failing.drain();
        assertThat(outbox("attempts = 1")).as("not due before the backoff").isOne();
        for (int i = 0; i < 2; i++) {
            Thread.sleep(600);
            failing.drain();
        }
        assertThat(outbox("dead_at IS NOT NULL AND attempts = 3 AND last_error = 'java.io.IOException'")).isOne();
        List<Event> delivered = new java.util.ArrayList<>();
        OutboxRelay working = relay(delivered::add, 3);
        assertThat(working.drain()).isZero();
        assertThat(working.requeue(event.id())).isTrue();
        assertThat(working.drain()).isOne();
        assertThat(delivered).extracting(Event::id).containsExactly(event.id());
    }

    @Test
    void parallelRelaysSkipLockedRows() throws Exception {
        for (int i = 0; i < 20; i++) {
            append(false);
        }
        var published = new ConcurrentLinkedQueue<UUID>();
        var bothHolding = new CountDownLatch(2);
        var serialized = new java.util.concurrent.atomic.AtomicBoolean();
        OutboxRelay.Publisher publisher = event -> {
            published.add(event.id());
            bothHolding.countDown();
            if (!bothHolding.await(10, TimeUnit.SECONDS)) {
                serialized.set(true);
            }
        };
        try (var pool = Executors.newFixedThreadPool(2)) {
            var first = pool.submit(() -> relay(publisher, 3).drain());
            var second = pool.submit(() -> relay(publisher, 3).drain());
            assertThat(first.get(30, TimeUnit.SECONDS) + second.get(30, TimeUnit.SECONDS)).isEqualTo(20);
        }
        assertThat(serialized).as("both relays held rows at the same time").isFalse();
        assertThat(published).hasSize(20).doesNotHaveDuplicates();
    }
}
