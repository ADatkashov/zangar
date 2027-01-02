package com.zangar.globaldata;

import java.util.List;
import java.util.UUID;

/** Wire format of the inbound endpoint: a batch of events and one verdict per event. */
public final class Delivery {
    public static final int MAX_BATCH = 100;

    private Delivery() { }

    public enum Status {
        /** Applied by this delivery. */
        APPLIED,
        /** Already applied; nothing changed. */
        DUPLICATE,
        /** Older than what the receiver holds; nothing changed. */
        STALE,
        /** Not applied; {@code code} says why. */
        REJECTED
    }

    public record Result(UUID eventId, Status status, String code, boolean retryable) {
        public static Result of(UUID eventId, Status status) {
            return new Result(eventId, status, null, false);
        }

        public static Result rejected(UUID eventId, String code, boolean retryable) {
            return new Result(eventId, Status.REJECTED, code, retryable);
        }
    }

    public record Batch(List<Envelope> events) { }

    public record Results(List<Result> results) { }

    /** Carries events to the platform. Throwing means "nothing is known to be delivered". */
    @FunctionalInterface
    public interface Transport {
        List<Result> send(List<Envelope> events) throws Exception;
    }
}
