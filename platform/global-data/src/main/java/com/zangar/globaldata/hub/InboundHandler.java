package com.zangar.globaldata.hub;

import com.zangar.globaldata.Envelope;
import java.util.Set;

/**
 * Applies one event type on the platform. Runs inside the inbox transaction: its writes and the inbox mark commit
 * together. Register one bean per type.
 */
public interface InboundHandler {
    enum Ordering {
        /** The payload is the aggregate's whole state: an older version than one already seen is dropped. */
        STATE,
        /** Every event matters (audit, consent, commands): all are applied, in whatever order they arrive. */
        FACT
    }

    String type();

    /** Highest payload contract version this handler understands. */
    default int maxSchemaVersion() {
        return 1;
    }

    Ordering ordering();

    /** Domains allowed to send this type. */
    Set<String> sources();

    void handle(Envelope event);

    /** Refuses an event; the code is stored on the sender's side, so it must not contain data. */
    final class Rejected extends RuntimeException {
        private final String code;
        private final boolean retryable;

        public Rejected(String code, boolean retryable) {
            super(code);
            this.code = code;
            this.retryable = retryable;
        }

        public String code() {
            return code;
        }

        public boolean retryable() {
            return retryable;
        }
    }
}
