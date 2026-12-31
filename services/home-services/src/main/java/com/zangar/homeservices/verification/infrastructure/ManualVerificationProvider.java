package com.zangar.homeservices.verification.infrastructure;

import com.zangar.homeservices.verification.domain.VerificationProvider;
import org.springframework.stereotype.Component;

/** Performs no check at all: an operator looks at the documents. */
@Component
class ManualVerificationProvider implements VerificationProvider {
    @Override
    public String code() {
        return "manual";
    }

    @Override
    public Screening screen(String subjectType, String type) {
        return Screening.MANUAL_REVIEW_REQUIRED;
    }
}
