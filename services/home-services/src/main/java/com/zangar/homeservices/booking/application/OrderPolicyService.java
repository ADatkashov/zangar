package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.application.PolicyViews.Policy;
import com.zangar.homeservices.booking.infrastructure.OrderPolicyRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Operator-configurable order rules (slot 110). Both values are enforced by the booking paths: the decision window sets the
 * deadline of new requests (existing deadlines are not moved), the minimum lead time hides and rejects near slots for
 * customers. Partner and operator reschedules are not limited by the lead time.
 */
@Service
public class OrderPolicyService {
    static final String ACTION = "settings.orders.update";

    private final OrderPolicyRepository repo;
    private final ControlEventLog audit;
    private final BookingGate gate;

    OrderPolicyService(OrderPolicyRepository repo, ControlEventLog audit, BookingGate gate) {
        this.repo = repo;
        this.audit = audit;
        this.gate = gate;
    }

    /** Call in the transaction that creates the order; throws {@code booking_limit_reached}. */
    public void requireMayBook(String consumer) {
        gate.requireAllowed(consumer);
    }

    /** Call after such a refusal, outside the rolled back transaction. */
    public void bookingRefused(String consumer) {
        gate.refused(consumer);
    }

    public Duration decisionWindow() {
        return Duration.ofMinutes(repo.value("decision_window_minutes"));
    }

    Duration minLead() {
        return Duration.ofMinutes(repo.value("min_lead_minutes"));
    }

    @Transactional(readOnly = true)
    public Policy policy() {
        return repo.policy(ACTION);
    }

    /** Optimistic: {@code version} is the one the operator read; a stale write is refused. The change is audited with it. */
    @Transactional
    public Policy change(Jwt actor, int decisionWindowMinutes, int minLeadMinutes, int version) {
        if (repo.update(actor.getSubject(), decisionWindowMinutes, minLeadMinutes, version) == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "stale_version", "The settings were changed by someone else");
        }
        audit.record(actor, ACTION, "window=" + decisionWindowMinutes + ";lead=" + minLeadMinutes);
        return repo.policy(ACTION);
    }
}
