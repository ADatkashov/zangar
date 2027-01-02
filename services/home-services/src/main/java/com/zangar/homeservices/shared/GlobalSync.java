package com.zangar.homeservices.shared;

/**
 * Where modules report changes of data the platform keeps a copy of (ADR-025). Implemented by the globalsync module;
 * with its switches off every call does nothing. Calls join the caller's transaction.
 */
public interface GlobalSync {

    /** The kinds of record this service reports; the current row is read when the change is reported. */
    enum Record { PROFILE, ADDRESS, OPERATOR, DEVICE, DELIVERY_PREF, COMPANY }

    /** The record changed or is gone. Never fails the caller: a resync repairs what could not be queued. */
    void changed(Record record, Object id);

    /** A marketing consent the person gave or withdrew just now, as this audience (CLIENT, PRO or BUSINESS). */
    void consent(String subject, String audience, String channel, boolean allowed);

    /** A notification setting the person switched just now; {@code allowed} is the permissive value. */
    void preference(String subject, String app, String setting, boolean allowed);

    /** True when the shared Identity sign-in may be disabled only after the platform has decided the deletion. */
    default boolean signInWaits() {
        return false;
    }

    /**
     * The account was purged here, in the caller's transaction on the primary shard. A failure stops the erasure: it is
     * retried.
     */
    default void accountPurged(String subject) { }

    /** The person's rows of the channel on the shard of the caller's transaction. */
    default void personPurged(String subject) { }
}
