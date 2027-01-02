package com.zangar.homeservices.verification.domain;

/**
 * The seam for a KYC/KYB service. No provider is approved or paid for, so the only implementation hands every request to
 * a person. A provider screens; it never decides: approval is always recorded by an operator.
 */
public interface VerificationProvider {
    enum Screening { MANUAL_REVIEW_REQUIRED }

    /** Short code kept on the request. */
    String code();

    /** Called when a request is submitted or appealed. */
    Screening screen(String subjectType, String type);
}
