package com.zangar.homeservices.booking.application.control;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.OperatorPrice;
import com.zangar.homeservices.booking.domain.OrderClosed;
import com.zangar.homeservices.booking.domain.OrderPriceChanged;
import com.zangar.homeservices.web.ApiException;
import java.util.Set;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Ends an order stuck in progress by an operator's decision of its dispute: completed for an amount the operator sets, or
 * cancelled. Runs inside the decision's transaction, which carries the audit record.
 */
@Service
public class OperatorOrderSettlement {
    private static final BookingScope ALL = new BookingScope(null, null, null);
    private static final Set<String> FROM = Set.of("in_progress");

    private final BookingRecords bookings;
    private final OperatorPrice price;
    private final ApplicationEventPublisher published;

    OperatorOrderSettlement(BookingRecords bookings, OperatorPrice price, ApplicationEventPublisher published) {
        this.bookings = bookings;
        this.price = price;
        this.published = published;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void complete(String actor, UUID id, int amountTenge, boolean anyAmount) {
        move(id, "completed");
        if (!anyAmount && !Integer.valueOf(amountTenge).equals(price.agreed(id))) { // rolls the whole decision back
            throw new ApiException(HttpStatus.FORBIDDEN, "amount_needs_finance",
                    "Only the amount the customer agreed to, unless the operator has the finance right");
        }
        price.set(id, amountTenge);
        published.publishEvent(new OrderPriceChanged(id));
        bookings.addEvent(id, "control", actor, "complete", "in_progress", "completed", "operator " + amountTenge);
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void cancel(String actor, UUID id) {
        move(id, "cancelled");
        price.withdrawOpen(id);
        bookings.addEvent(id, "control", actor, "cancel", "in_progress", "cancelled", "operator");
        bookings.setCancelReasonCategory(id, "other");
        published.publishEvent(new OrderClosed(id));
    }

    private void move(UUID id, String to) {
        bookings.lock(id);
        bookings.statusOf(ALL, id).orElseThrow(BookingAccess::notFound);
        if (!bookings.transition(ALL, id, FROM, to, BookingLifecycle.KEEP)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The order is no longer in progress");
        }
    }
}
