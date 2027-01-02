package com.zangar.globaldata;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.producer.Outbox;
import com.zangar.globaldata.producer.OutboxRelay;
import java.io.IOException;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

/** Domain to platform: outbox, relay, inbox. */
@Timeout(60)
class OutboundTest {
    private TwoDatabases db;

    @BeforeEach
    void databases() {
        db = new TwoDatabases();
    }

    private String platformLabel(String id) {
        return db.platformDb.queryForObject("SELECT label FROM item WHERE id = ?", String.class, id);
    }

    @Test
    void anEventLeavesOnlyWithItsBusinessTransaction() {
        assertThatThrownBy(() -> db.outbox.append(Outbox.Change.of("reference.item.changed", "item", "a",
                TwoDatabases.label("x")))).isInstanceOf(IllegalStateException.class);
        db.domainTx.executeWithoutResult(tx -> {
            db.outbox.append(Outbox.Change.of("reference.item.changed", "item", "a", TwoDatabases.label("x")));
            tx.setRollbackOnly();
        });
        assertThat(db.count(db.domainDb, "SELECT count(*) FROM global_outbox")).isZero();
    }

    @Test
    void deliveredRowsKeepNoPayload() {
        db.write("a", "secret-label");
        OutboxRelay relay = db.relay(db.direct(), 3);
        assertThat(relay.drain()).isEqualTo(1);
        assertThat(platformLabel("a")).isEqualTo("secret-label");
        assertThat(db.domainDb.queryForObject("SELECT payload::text FROM global_outbox", String.class))
                .isEqualTo("{}");
        assertThat(db.meters.get("zangar.global.outbox.pending").gauge().value()).isZero();
    }

    @Test
    void aLostAnswerIsDeliveredAgainAndAppliedOnce() {
        db.write("a", "one");
        OutboxRelay losing = db.relay(events -> {
            db.direct().send(events);
            throw new IOException("connection reset");
        }, 3);
        assertThat(losing.drain()).isZero();
        List<Delivery.Result> seen = new ArrayList<>();
        assertThat(db.relay(events -> {
            seen.addAll(db.direct().send(events));
            return seen;
        }, 3).drain()).isEqualTo(1);
        assertThat(seen).extracting(Delivery.Result::status).containsExactly(Delivery.Status.DUPLICATE);
        assertThat(db.count(db.platformDb, "SELECT position FROM global_state")).isEqualTo(1);
    }

    @Test
    void anOlderStateArrivingLateIsDropped() {
        Envelope first = db.write("a", "old");
        Envelope second = db.write("a", "new");
        assertThat(second.version()).isGreaterThan(first.version());
        assertThat(db.inbox.receive("home", second).status()).isEqualTo(Delivery.Status.APPLIED);
        assertThat(db.inbox.receive("home", first).status()).isEqualTo(Delivery.Status.STALE);
        assertThat(db.inbox.receive("home", first).status()).isEqualTo(Delivery.Status.DUPLICATE);
        assertThat(platformLabel("a")).isEqualTo("new");
    }

    @Test
    void factsAreAllAppliedInAnyOrder() {
        List<Envelope> facts = new ArrayList<>();
        for (String label : List.of("opt-in", "opt-out")) {
            facts.add(db.domainTx.execute(tx -> db.outbox.append(Outbox.Change.of("reference.note.recorded", "note",
                    "u1", TwoDatabases.label(label)))));
        }
        Collections.reverse(facts);
        facts.forEach(fact -> assertThat(db.inbox.receive("home", fact).status()).isEqualTo(Delivery.Status.APPLIED));
        assertThat(db.count(db.platformDb, "SELECT count(*) FROM fact")).isEqualTo(2);
    }

    @Test
    void aPlatformCrashLeavesNothingBehindAndTheRetrySucceeds() {
        db.write("a", "one");
        db.platformFault = event -> {
            throw new IllegalStateException("crash before commit");
        };
        assertThat(db.relay(db.direct(), 5).drain()).isZero();
        assertThat(db.count(db.platformDb, "SELECT (SELECT count(*) FROM global_inbox) + "
                + "(SELECT count(*) FROM item) + (SELECT count(*) FROM global_state) + "
                + "(SELECT count(*) FROM global_source_version)")).isZero();
        db.platformFault = event -> { };
        assertThat(db.relay(db.direct(), 5).drain()).isEqualTo(1);
        assertThat(platformLabel("a")).isEqualTo("one");
    }

    @Test
    void anOutageNeverBecomesADeadLetter() {
        db.write("a", "one");
        OutboxRelay down = db.relay(events -> {
            throw new IOException("no route");
        }, 2);
        for (int i = 0; i < 6; i++) {
            down.drain();
        }
        assertThat(db.count(db.domainDb, "SELECT count(*) FROM global_outbox WHERE dead_at IS NULL "
                + "AND attempts = 0 AND failures = 6 AND last_error = 'IOException'")).isEqualTo(1);
    }

    @Test
    void aRejectedEventBecomesADeadLetterAndCanBeRequeued() {
        UUID id = db.domainTx.execute(tx -> db.outbox.append(Outbox.Change.of("reference.unknown.type", "item", "a",
                TwoDatabases.label("x")))).eventId();
        OutboxRelay relay = db.relay(db.direct(), 3);
        relay.drain();
        relay.drain();
        assertThat(db.count(db.domainDb, "SELECT count(*) FROM global_outbox WHERE dead_at IS NULL")).isEqualTo(1);
        relay.drain();
        assertThat(db.count(db.domainDb, "SELECT count(*) FROM global_outbox WHERE dead_at IS NOT NULL AND "
                + "last_error = 'unknown_type'")).isEqualTo(1);
        assertThat(relay.drain()).isZero();
        assertThat(db.meters.get("zangar.global.outbox.dead").gauge().value()).isEqualTo(1);
        assertThat(db.outbox.requeue(id)).isTrue();
        assertThat(db.count(db.domainDb, "SELECT count(*) FROM global_outbox WHERE dead_at IS NULL "
                + "AND attempts = 0")).isEqualTo(1);
    }

    @Test
    void permanentRefusalsAreNotRetried() {
        Envelope event = db.write("a", "one");
        assertThat(db.inbox.receive("beauty", event))
                .isEqualTo(Delivery.Result.rejected(event.eventId(), "source_mismatch", false));
        db.inbox.receive("home", event);
        Envelope forged = new Envelope(event.eventId(), "home", event.type(), 1, "item", "a", event.version(),
                event.occurredAt(), null, false, TwoDatabases.label("changed"));
        assertThat(db.inbox.receive("home", forged))
                .isEqualTo(Delivery.Result.rejected(event.eventId(), "event_id_reused", false));
        Envelope future = new Envelope(UUID.randomUUID(), "home", event.type(), 2, "item", "a",
                event.version() + 1, event.occurredAt(), null, false, TwoDatabases.label("z"));
        assertThat(db.inbox.receive("home", future))
                .isEqualTo(Delivery.Result.rejected(future.eventId(), "unsupported_version", true));
        assertThat(platformLabel("a")).isEqualTo("one");
    }

    @Test
    void aRelayThatDiesReleasesItsRowsWhenTheLeaseEnds() throws InterruptedException {
        db.write("a", "one");
        OutboxRelay dying = new OutboxRelay(db.domain, events -> {
            throw new Error("process killed");
        }, new OutboxRelay.Settings(10, 3, Duration.ZERO, Duration.ZERO, Duration.ofMillis(500)), db.meters);
        assertThatThrownBy(dying::drain).isInstanceOf(Error.class);
        assertThat(db.relay(db.direct(), 3).drain()).isZero();
        Thread.sleep(700);
        assertThat(db.relay(db.direct(), 3).drain()).isEqualTo(1);
    }

    @Test
    void concurrentRelaysDoNotSendTheSameRow() throws Exception {
        for (int i = 0; i < 60; i++) {
            db.write("item-" + i, "x");
        }
        List<UUID> sent = Collections.synchronizedList(new ArrayList<>());
        OutboxRelay relay = db.relay(events -> {
            events.forEach(event -> sent.add(event.eventId()));
            Thread.sleep(50);
            return db.direct().send(events);
        }, 3);
        try (var pool = Executors.newFixedThreadPool(2)) {
            List<Future<?>> workers = new ArrayList<>();
            for (int i = 0; i < 2; i++) {
                workers.add(pool.submit(() -> {
                    while (relay.drain() > 0) {
                        // until empty
                    }
                }));
            }
            for (Future<?> worker : workers) {
                worker.get();
            }
        }
        assertThat(sent).hasSize(60).doesNotHaveDuplicates();
    }

    @Test
    void erasureDropsUndeliveredEventsBeforeTheTombstone() {
        db.write("a", "personal");
        db.domainTx.executeWithoutResult(tx -> {
            assertThat(db.outbox.erase("item", "a")).isEqualTo(1);
            db.outbox.append(Outbox.Change.tombstone("reference.item.changed", "item", "a"));
        });
        assertThat(db.relay(db.direct(), 3).drain()).isEqualTo(1);
        assertThat(db.count(db.domainDb, "SELECT count(*) FROM global_outbox WHERE payload::text <> '{}'")).isZero();
        assertThat(db.platformDb.queryForObject("SELECT deleted FROM global_state", Boolean.class)).isTrue();
    }

    @Test
    void aBatchNeverExceedsWhatThePlatformAccepts() {
        for (int i = 0; i < 130; i++) {
            db.write("item-" + i, "x");
        }
        OutboxRelay greedy = new OutboxRelay(db.domain, db.direct(), new OutboxRelay.Settings(1000, 3,
                Duration.ZERO, Duration.ZERO, Duration.ofMinutes(1)), db.meters);
        assertThat(greedy.drain()).isEqualTo(Delivery.MAX_BATCH);
        assertThat(greedy.drain()).isEqualTo(30);
    }

    @Test
    void anEnvelopeNeverPrintsItsPayload() {
        assertThat(db.write("a", "private-value").toString()).doesNotContain("private-value");
    }
    @Test
    void theSameEventsDeliveredConcurrentlyAreAppliedOnce() throws Exception {
        List<Envelope> events = new ArrayList<>();
        for (int i = 0; i < 20; i++) {
            events.add(db.write("item-" + i, "x"));
            events.add(db.domainTx.execute(tx -> db.outbox.append(Outbox.Change.of("reference.note.recorded", "note",
                    "u1", TwoDatabases.label("note")))));
        }
        int senders = 4;
        var start = new java.util.concurrent.CountDownLatch(1);
        List<Delivery.Result> results = Collections.synchronizedList(new ArrayList<>());
        try (var pool = Executors.newFixedThreadPool(senders)) {
            List<Future<?>> workers = new ArrayList<>();
            for (int i = 0; i < senders; i++) {
                workers.add(pool.submit(() -> {
                    start.await();
                    events.forEach(event -> results.add(db.inbox.receive("home", event)));
                    return null;
                }));
            }
            start.countDown();
            for (Future<?> worker : workers) {
                worker.get();
            }
        }
        // A loser of a race may be asked to try again; nothing is refused for good, and each event is applied once.
        assertThat(results).filteredOn(r -> r.status() == Delivery.Status.APPLIED)
                .extracting(Delivery.Result::eventId).doesNotHaveDuplicates().hasSize(events.size());
        assertThat(results).filteredOn(r -> r.status() == Delivery.Status.REJECTED)
                .allSatisfy(r -> assertThat(r.retryable()).isTrue());
        events.forEach(event -> assertThat(db.inbox.receive("home", event).status())
                .isEqualTo(Delivery.Status.DUPLICATE));
        assertThat(db.count(db.platformDb, "SELECT count(*) FROM fact")).isEqualTo(20);
        assertThat(db.count(db.platformDb, "SELECT count(*) FROM item")).isEqualTo(20);
        assertThat(db.count(db.platformDb, "SELECT head FROM global_stream WHERE stream = 'reference'"))
                .isEqualTo(20);
    }
}
