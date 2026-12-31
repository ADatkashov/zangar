package com.zangar.homeservices.trust.domain;

/** The policies that can be written; the wire name is the lower-case constant, as V131 constrains it. */
public enum PolicyKey {
    ACCESS, ACCOUNT_RECOVERY, ACCEPTABLE_CONTENT, VERIFICATION, DATA_RETENTION, INCIDENT_RESPONSE, OPERATOR_CONDUCT,
    VENDOR_REVIEW, BACKUP;

    public String wire() { return name().toLowerCase(java.util.Locale.ROOT); }
}
