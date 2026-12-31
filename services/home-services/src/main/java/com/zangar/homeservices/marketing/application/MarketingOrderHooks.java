package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.booking.domain.OrderClosed;
import com.zangar.homeservices.booking.domain.OrderPriceChanged;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

/**
 * A closed order gives its reserved discount back to the promo's limits and budget. Deliberately synchronous: it joins the
 * closing transaction, and releasing is a no-op for an order without a reservation.
 */
@Component
public class MarketingOrderHooks {
    private final PromoService promos;

    MarketingOrderHooks(PromoService promos) {
        this.promos = promos;
    }

    @EventListener
    void onOrderClosed(OrderClosed event) {
        promos.releaseOrder(event.orderId());
    }

    /** Same transaction as the approval, so the discount never lags behind the order value. */
    @EventListener
    void onOrderPriceChanged(OrderPriceChanged event) {
        promos.reprice(event.orderId());
    }
}
