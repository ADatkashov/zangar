package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.payments.domain.OrderPaid;
import com.zangar.homeservices.payments.domain.OrderRefunded;
import org.springframework.context.event.EventListener;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Referral rewards react to a successful payment only after the payment transaction has committed, in their own
 * transaction, and never propagate an error. Promo redemption is money, so it commits or fails with the payment. Idempotent (see ReferralService.qualifyOrder).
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

    /** Part of the payment itself, whatever the flags say: the order was charged less, so the discount is spent. */
    @EventListener
    void redeemPromoOfPaidOrder(OrderPaid event) {
        promos.redeemOrder(event.orderId());
    }

    /** Everything the customer paid came back: the discount returns to the code's limits and budget. */
    @EventListener
    void reversePromoOfRefundedOrder(OrderRefunded event) {
        promos.reverseOrder(event.orderId());
    }
}
