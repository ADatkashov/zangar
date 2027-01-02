package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.account.domain.PersonalDataErasure;
import com.zangar.homeservices.trust.infrastructure.FraudRepository;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Signals, cases and case history about a deleted account are removed; the database allows it only then (V124). */
@Component
class FraudErasure implements PersonalDataErasure {
    private final FraudRepository fraud;

    FraudErasure(FraudRepository fraud) {
        this.fraud = fraud;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void erase(String subject) {
        fraud.erase(subject);
    }
}
