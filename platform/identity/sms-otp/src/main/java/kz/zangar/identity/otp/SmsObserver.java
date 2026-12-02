package kz.zangar.identity.otp;

/** Metrics/audit hook. Arguments are fixed low-cardinality enums: never phone numbers, codes, user ids or free text. */
public interface SmsObserver {
    SmsObserver NOOP = (provider, outcome) -> { };

    /** outcome: sent | duplicate_suppressed | rate_limited_budget | rejected_destination | circuit_open | timeout | failed | retried. */
    void record(String provider, String outcome);
}
