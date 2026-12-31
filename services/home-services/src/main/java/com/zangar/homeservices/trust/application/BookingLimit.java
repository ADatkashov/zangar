package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.booking.application.BookingGate;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.application.TrustDtos.RuleView;
import com.zangar.homeservices.trust.domain.RuleMode;
import com.zangar.homeservices.trust.infrastructure.FraudRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * {@code client_booking_burst} in ENFORCE mode: refuses one new order while the customer already has the threshold of
 * orders inside the window. Nothing is stored about the account and it lapses as the window moves. Orders placed at
 * the same moment in cities of different shards can both pass.
 */
@Component
class BookingLimit implements BookingGate {
    private static final String RULE = "client_booking_burst";
    private static final Logger log = LoggerFactory.getLogger(BookingLimit.class);

    private final FraudRepository fraud;
    private final SecurityEvents events;
    private final Clock clock;

    BookingLimit(FraudRepository fraud, SecurityEvents events, Clock clock) {
        this.fraud = fraud;
        this.events = events;
        this.clock = clock;
    }

    @Override
    public void requireAllowed(String consumer) {
        RuleView rule;
        try {
            rule = fraud.ruleInForce(RULE);
        } catch (DataAccessException e) {
            // With several shards the rules are read on the primary; its outage must not stop orders elsewhere.
            if (!fraud.severalShards()) throw e;
            log.warn("booking limit not checked: rules are unreadable", e);
            return;
        }
        if (!RuleMode.ENFORCE.name().equals(rule.mode())) return;
        fraud.lockSubject(consumer); // parallel requests of one person cannot pass together
        OffsetDateTime since = OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC).minusMinutes(rule.windowMinutes());
        if (fraud.count(RULE, consumer, since) >= rule.threshold()) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "booking_limit_reached",
                    "Too many new orders in a short time. Try again later or contact support.");
        }
    }

    @Override
    public void refused(String consumer) {
        events.record(new SecurityEvents.Event(SecurityEvents.Type.BOOKING_REFUSED_BY_RULE, consumer, "booking.create",
                "risk_rule", RULE, "booking_limit_reached", null));
    }
}
