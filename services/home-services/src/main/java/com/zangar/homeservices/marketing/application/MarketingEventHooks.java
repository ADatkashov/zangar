package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.booking.domain.OrderClosed;
import com.zangar.homeservices.marketing.domain.PromoEligibility;
import com.zangar.homeservices.marketing.infrastructure.MarketingEventRepository;
import com.zangar.homeservices.marketing.infrastructure.MarketingEventRepository.OrderFacts;
import com.zangar.homeservices.payments.domain.OrderPaid;
import com.zangar.homeservices.shared.Shards;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Backend-owned analytics events. They are written just before the business transaction commits, behind a savepoint of
 * that transaction, and an error is logged and swallowed: analytics must never break an order or a payment. A second
 * transaction after commit would need a second pooled connection while the first is still held, which exhausts a small
 * pool. One event per order (dedupe key), so a repeated domain event changes nothing.
 */
@Component
class MarketingEventHooks {
    private static final Logger LOG = LoggerFactory.getLogger(MarketingEventHooks.class);

    private final MarketingEventService events;
    private final MarketingEventRepository repository;
    private final TransactionTemplate tx;
    private final TransactionTemplate outside;
    private final Shards shards;

    MarketingEventHooks(MarketingEventService events, MarketingEventRepository repository, PlatformTransactionManager txManager,
                        Shards shards) {
        this.events = events;
        this.repository = repository;
        this.tx = new TransactionTemplate(txManager);
        this.tx.setPropagationBehavior(TransactionDefinition.PROPAGATION_NESTED);
        this.outside = new TransactionTemplate(txManager);
        this.outside.setPropagationBehavior(TransactionDefinition.PROPAGATION_NOT_SUPPORTED);
        this.shards = shards;
    }

    /** An order was cancelled or declined. */
    @TransactionalEventListener(phase = TransactionPhase.BEFORE_COMMIT, fallbackExecution = true)
    void onOrderClosed(OrderClosed event) {
        emit(event.orderId(), o -> events.record("booking_cancelled", "booking-cancelled:" + event.orderId(), o.consumer(),
                PromoEligibility.SERVICE_ID, o.city(), null, Map.of("service", o.offerId().toString(), "reason", o.status())));
    }

    /** A payment was confirmed. The amount is the recorded payment of the order, never a client value. */
    @TransactionalEventListener(phase = TransactionPhase.BEFORE_COMMIT, fallbackExecution = true)
    void onOrderPaid(OrderPaid event) {
        emit(event.orderId(), o -> events.record("order_paid", "order-paid:" + event.orderId(), o.consumer(),
                PromoEligibility.SERVICE_ID, o.city(), null, Map.of("amount_tenge", o.paidTenge())));
    }

    private void emit(UUID orderId, Consumer<OrderFacts> write) {
        swallowing(orderId, () -> {
            if (!shards.several()) {
                tx.executeWithoutResult(s -> repository.orderFacts(orderId).ifPresent(write));
                return;
            }
            // The order is read on its own shard. Marketing events belong to the primary, which cannot join the order's
            // transaction, so they are written once the order has committed.
            var facts = tx.execute(s -> repository.orderFacts(orderId));
            facts.ifPresent(found -> onceCommitted(() -> swallowing(orderId, () -> writeOnPrimary(found, write))));
        });
    }

    private void writeOnPrimary(OrderFacts found, Consumer<OrderFacts> write) {
        outside.executeWithoutResult(o -> shards.onPrimary(() -> {
            tx.executeWithoutResult(s -> write.accept(found));
            return null;
        }));
    }

    private static void onceCommitted(Runnable action) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            action.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                action.run();
            }
        });
    }

    private void swallowing(UUID orderId, Runnable action) {
        try {
            action.run();
        } catch (RuntimeException e) {
            LOG.warn("marketing event skipped for order {}: {}", orderId, e.getClass().getSimpleName());
        }
    }
}
