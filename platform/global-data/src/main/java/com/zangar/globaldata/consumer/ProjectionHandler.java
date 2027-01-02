package com.zangar.globaldata.consumer;

import com.zangar.globaldata.Envelope;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Writes one stream into local tables. Calls run in the transaction that advances the cursor, and may repeat a state
 * during a resynchronisation, so both must be idempotent.
 */
public interface ProjectionHandler {
    String stream();

    /** Highest payload contract version this consumer understands; a newer one stops the stream, not skips it. */
    default int maxSchemaVersion() {
        return 1;
    }

    void upsert(Envelope state, JdbcTemplate jdbc);

    void remove(String aggregateType, String aggregateId, JdbcTemplate jdbc);

    /**
     * A resynchronisation did not find an aggregate held here: gone without a tombstone. Consumers for whom a tombstone
     * triggers more than dropping a copy (an erasure) override this.
     */
    default void orphan(String aggregateType, String aggregateId, JdbcTemplate jdbc) {
        remove(aggregateType, aggregateId, jdbc);
    }
}
