package kz.zangar.identity.otp;

/**
 * Contract for delivering a one-time code. A real provider (Kazakhstan SMS gateway) implements this interface; adding one
 * requires owner approval (paid service) and registration in {@link SmsProviders}. Implementations must not log the text or the
 * number. Production wiring always wraps a provider in {@link ResilientSmsProvider}.
 */
public interface SmsProvider {
    /** Stable identifier used in configuration, e.g. "fake". Used as a metrics label: low cardinality, never user data. */
    String id();

    /** Delivers {@code text} to {@code e164}. Throw {@link SmsException} on failure; the caller fails closed. */
    void send(String e164, String text) throws SmsException;

    /**
     * Idempotent submit: calling it again with the same {@code idempotencyKey} must NOT produce a second SMS.
     * Providers without server-side idempotency keep the default and report {@link #idempotent()} = false, which makes
     * the resilience layer refuse to retry ambiguous failures (timeouts). Returns the provider message id for status polling.
     */
    default String submit(String idempotencyKey, String e164, String text) throws SmsException {
        send(e164, text);
        return idempotencyKey;
    }

    default boolean idempotent() { return false; }

    /** Delivery receipt lookup (DLR). Optional; UNKNOWN when the provider has none. */
    default DeliveryStatus status(String messageId) { return DeliveryStatus.UNKNOWN; }

    enum DeliveryStatus { ACCEPTED, DELIVERED, FAILED, UNKNOWN }

    final class SmsException extends Exception {
        private final boolean retryable;

        /** Non-retryable (the safe default: a retry could duplicate the SMS). */
        public SmsException(String message, Throwable cause) {
            this(message, cause, false);
        }

        /** {@code retryable} only when the provider certainly did not accept the message (connect refused, 429, 5xx before accept). */
        public SmsException(String message, Throwable cause, boolean retryable) {
            super(message, cause);
            this.retryable = retryable;
        }

        public boolean retryable() { return retryable; }
    }
}
