package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.payments.domain.OrderPaid;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Marketing reacts to a successful payment just before the payment transaction commits, behind a savepoint of that
 * transaction, and never propagates an error: a marketing failure must not affect money. A second transaction after
 * commit would need a second pooled connection while the first is still held. Idempotent (see ReferralService.qualifyOrder).
 */
@Component
class MarketingPaymentHooks {
    private static final Logger LOG = LoggerFactory.getLogger(MarketingPaymentHooks.class);

    private final ReferralService referrals;
    private final PromoService promos;
    private final MarketingFlags flags;
    private final TransactionTemplate tx;

    MarketingPaymentHooks(ReferralService referrals, PromoService promos, MarketingFlags flags, PlatformTransactionManager txManager) {
        this.referrals = referrals;
        this.promos = promos;
        this.flags = flags;
        this.tx = new TransactionTemplate(txManager);
        this.tx.setPropagationBehavior(TransactionDefinition.PROPAGATION_NESTED);
    }

    @TransactionalEventListener(phase = TransactionPhase.BEFORE_COMMIT)
    void onOrderPaid(OrderPaid event) {
        try {
            if (!flags.enabled("marketing.referrals")) return;
            tx.executeWithoutResult(s -> referrals.qualifyOrder(event.orderId()));
        } catch (RuntimeException e) {
            LOG.warn("referral qualification skipped for order {}: {}", event.orderId(), e.toString());
        }
    }

    /** Runs whatever the flags say: an existing reservation must not outlive the payment of its order. */
    @TransactionalEventListener(phase = TransactionPhase.BEFORE_COMMIT)
    void releasePromoOfPaidOrder(OrderPaid event) {
        try {
            tx.executeWithoutResult(s -> promos.releasePaidOrder(event.orderId()));
        } catch (RuntimeException e) {
            LOG.warn("promo reservation not released for paid order {}: {}", event.orderId(), e.toString());
        }
    }
}
