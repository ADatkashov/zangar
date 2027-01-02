package com.zangar.homeservices.notifications.application;

import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.notifications.domain.PushTemplates;
import com.zangar.homeservices.notifications.infrastructure.NotificationOutboxRepository;
import com.zangar.homeservices.notifications.infrastructure.NotificationOutboxRepository.Claim;
import com.zangar.homeservices.notifications.infrastructure.NotificationOutboxRepository.Recipient;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorPermission;
import com.zangar.homeservices.shared.Shards;
import java.util.HashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ThreadLocalRandom;
import java.util.concurrent.TimeUnit;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** A single bounded sender, independent of the booking deadline scheduler. No transaction spans I/O. */
@Component
@ConditionalOnProperty(name = "notifications.push.enabled", havingValue = "true")
public final class PushWorker {
    private final NotificationOutboxRepository outbox;
    /** Null outside a Spring context: the one database of the repository. */
    private Shards shards;
    private final PushProvider provider;
    private final MeterRegistry metrics;
    private volatile NotificationOutboxRepository.Backlog backlog;
    private final java.util.concurrent.ScheduledExecutorService executor =
            Executors.newSingleThreadScheduledExecutor(Thread.ofPlatform().daemon().name("home-push").factory());

    private final OperatorDirectory operators;

    public PushWorker(NotificationOutboxRepository outbox, PushProvider provider, MeterRegistry metrics,
                      OperatorDirectory operators) {
        this.operators = operators;
        this.outbox = outbox;
        this.provider = provider;
        this.metrics = metrics;
        metrics.counter("notifications.worker.errors");
        metrics.counter("notifications.backlog.errors");
        metrics.gauge("notifications.outbox.pending", this, w -> w.value(NotificationOutboxRepository.Backlog::pending));
        metrics.gauge("notifications.outbox.oldest.seconds", this, w -> w.value(NotificationOutboxRepository.Backlog::oldestSeconds));
        metrics.gauge("notifications.outbox.stuck", this, w -> w.value(NotificationOutboxRepository.Backlog::stuck));
    }

    @org.springframework.beans.factory.annotation.Autowired
    void shards(Shards shards) {
        this.shards = shards;
    }

    private double value(java.util.function.ToDoubleFunction<NotificationOutboxRepository.Backlog> measure) {
        var snapshot = backlog;
        return snapshot == null ? Double.NaN : measure.applyAsDouble(snapshot);
    }

    @PostConstruct
    void start() {
        executor.scheduleWithFixedDelay(() -> {
            Runnable round = () -> {
                reminders();
                outbox.expire();
                for (int i = 0; i < 10 && !Thread.currentThread().isInterrupted() && deliverOne(); i++) {
                    // Claim only as capacity becomes available.
                }
            };
            shards.everyShard(round, failure -> metrics.counter("notifications.worker.errors").increment());
            try {
                backlog = shards.onPrimary(outbox::backlog);
            } catch (RuntimeException ignored) {
                backlog = null;
                metrics.counter("notifications.backlog.errors").increment();
            }
        }, 5, 15, TimeUnit.SECONDS);
    }

    @PreDestroy
    void stop() { executor.shutdownNow(); }

    public void reminders() {
        outbox.insertReminders();
    }

    /** Checked at send time (ADR-016), so deactivation also stops pushes that are already queued. */
    private boolean readsOrders(String subject) {
        java.util.function.Supplier<Boolean> allowed = () -> operators.roleOf(subject)
                .map(role -> role.allows(OperatorPermission.ORDERS_READ)).orElse(false);
        return shards == null ? allowed.get() : shards.onPrimary(allowed);
    }

    static long retrySeconds(int attempt) {
        long base = 60L << (attempt - 1);
        return base + ThreadLocalRandom.current().nextLong(base / 2);
    }

    public boolean deliverOne() {
        Claim claim = outbox.claim().orElse(null);
        if (claim == null) return false;
        Recipient recipient = outbox.recipient(claim.id()).orElse(null);
        String status = "suppressed";
        if (recipient == null && outbox.discardOrphan(claim.id())) return true;
        if (recipient != null && "control".equals(recipient.app())) {
            try {
                if (!readsOrders(recipient.subject())) {
                    recipient = null; // deactivated or never assigned: the Keycloak role alone does not entitle to order data
                }
            } catch (RuntimeException unavailable) {
                // Operators live on the primary shard: retry this row later without stopping the rest of the round.
                metrics.counter("notifications.worker.errors").increment();
                outbox.finish(claim, claim.attempt() == 7 ? "dead" : "queued", retrySeconds(claim.attempt()));
                return true;
            }
        }
        if (recipient != null && PushTemplates.silent(PushTemplates.HOME,recipient.app(),recipient.action())) {
            recipient = null; // internal step, never shown to this audience
        }
        if (recipient != null) {
            var data = new HashMap<String,String>();
            data.put("app",recipient.app());
            data.put("domain","home");
            data.put("action",recipient.action());
            data.put("eventId",recipient.event().replaceFirst("^booking_event:", ""));
            if (recipient.booking() != null) data.put("bookingId",recipient.booking());
            if (recipient.target() != null) data.put("targetId",recipient.target());
            var content = PushTemplates.render(new PushTemplates.Facts(PushTemplates.HOME,recipient.app(),recipient.action(),
                    recipient.locale(),recipient.orderNumber(),recipient.service(),recipient.slot(),recipient.status(),
                    recipient.hideDetails(),java.time.Instant.now()));
            boolean wanted = switch (PushTemplates.Category.ofChannel(content.category())) {
                case ORDERS -> recipient.orders();
                case REMINDERS -> recipient.reminders();
                case SUPPORT -> recipient.support();
            };
            var result = PushProvider.Result.SUPPRESSED;
            if (wanted) {
                var token = recipient.token();
                result = metrics.timer("notifications.provider").record(() -> provider.send(token, content, data));
            }
            metrics.counter("notifications.push","result",result.name(),"app",recipient.app()).increment();
            status = switch (result) {
                case SENT -> "accepted";
                case SUPPRESSED -> "suppressed"; // the user switched this category off
                case FAILED -> "dead";
                case RETRY -> claim.attempt() == 7 ? "dead" : "queued";
                case INVALID -> {
                    outbox.deleteDevice(recipient.id(), recipient.token());
                    yield "suppressed";
                }
            };
        }
        outbox.finish(claim, status, retrySeconds(claim.attempt()));
        metrics.counter("notifications.delivery", "status", status).increment();
        return true;
    }
}
