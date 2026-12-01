package kz.zangar.identity.otp;

/**
 * Contract for delivering a one-time code. A real provider (Kazakhstan SMS gateway) implements this interface; adding one
 * requires owner approval (paid service) and registration in {@link SmsProviders}. Implementations must not log the text.
 */
public interface SmsProvider {
    /** Stable identifier used in configuration, e.g. "fake". */
    String id();

    /** Delivers {@code text} to {@code e164}. Throw {@link SmsException} on failure; the caller fails closed. */
    void send(String e164, String text) throws SmsException;

    final class SmsException extends Exception {
        public SmsException(String message, Throwable cause) {
            super(message, cause);
        }
    }
}
