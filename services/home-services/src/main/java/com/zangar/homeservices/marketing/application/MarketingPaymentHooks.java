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
 * Marketing reacts to a successful payment only after the payment transaction has committed, in its own transaction,
 * and never propagates an error: a marketing failure must not affect money. Idempotent (see ReferralService.qualifyOrder).
 */
@Component
class MarketingPaymentHooks {
    private static final Logger LOG = LoggerFactory.getLogger(MarketingPaymentHooks.class);

    private final ReferralService referrals;
    private final MarketingFlags flags;
    private final TransactionTemplate tx;

    MarketingPaymentHooks(ReferralService referrals, MarketingFlags flags, PlatformTransactionManager txManager) {
        this.referrals = referrals;
        this.flags = flags;
        this.tx = new TransactionTemplate(txManager);
        this.tx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    void onOrderPaid(OrderPaid event) {
        try {
            if (!flags.enabled("marketing.referrals")) return;
            tx.executeWithoutResult(s -> referrals.qualifyOrder(event.orderId()));
        } catch (RuntimeException e) {
            LOG.warn("referral qualification skipped for order {}: {}", event.orderId(), e.toString());
        }
    }
}
