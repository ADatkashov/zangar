package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.account.application.ErasedAccounts;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.application.TrustDtos.RuleView;
import com.zangar.homeservices.trust.domain.RuleMode;
import com.zangar.homeservices.trust.infrastructure.FraudRepository;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Evaluates the rules in force. It only records: a signal (at most one per rule version and subject within the window)
 * and, for MANUAL_REVIEW and ENFORCE, a case for a human. Nobody is ever blocked or restricted here.
 */
@Service
public class FraudEvaluation {
    private static final String SYSTEM = "system";

    private final FraudRepository fraud;
    private final SecurityEvents events;
    private final Clock clock;
    private final ErasedAccounts erased;

    FraudEvaluation(FraudRepository fraud, SecurityEvents events, Clock clock, ErasedAccounts erased) {
        this.erased = erased;
        this.fraud = fraud;
        this.events = events;
        this.clock = clock;
    }

    /** Number of new signals. */
    @Transactional
    public int evaluate() {
        fraud.lockEvaluation();
        OffsetDateTime now = OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC).truncatedTo(ChronoUnit.MICROS);
        int signals = 0;
        for (RuleView rule : fraud.currentRules()) {
            if (!RuleMode.DISABLED.name().equals(rule.mode())) signals += evaluate(rule, now);
        }
        return signals;
    }

    private int evaluate(RuleView rule, OffsetDateTime now) {
        OffsetDateTime since = now.minusMinutes(rule.windowMinutes());
        int signals = 0;
        for (var o : fraud.observe(rule.key(), rule.threshold(), since)) {
            // Orders of a deleted account stay as business records; nothing new is recorded about it.
            if (erased.erased(o.subject()) || fraud.signalled(rule, o.subject(), since)) continue;
            String explanation = "Rule " + rule.key() + " v" + rule.version() + ": observed " + o.observed() + " within "
                    + rule.windowMinutes() + " minutes, threshold " + rule.threshold();
            long signal = fraud.insertSignal(rule, o, explanation, fraud.facts(rule.key(), o.subject(), since), now);
            signals++;
            if (!RuleMode.MONITOR_ONLY.name().equals(rule.mode())) openCase(rule, o.subject(), signal, explanation, now);
        }
        return signals;
    }

    private void openCase(RuleView rule, String subject, long signal, String explanation, OffsetDateTime now) {
        UUID id = UUID.randomUUID();
        if (!fraud.openCase(id, rule.key(), subject, signal, now)) return;
        fraud.appendCaseEvent(id, "OPEN", explanation, SYSTEM);
        events.record(new SecurityEvents.Event(SecurityEvents.Type.FRAUD_CASE_OPENED, SYSTEM, "fraud.case_open", "fraud_case",
                id.toString(), rule.key(), null));
    }
}
