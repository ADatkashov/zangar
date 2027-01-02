package com.zangar.homeservices.globalsync.infrastructure;

import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The channel's own rows about a person: deletions in work, restrictions and queued events. */
@Repository
public class ChannelStore {
    public record Erasure(boolean erased, boolean purgedHere, String answer) { }

    private final JdbcClient db;

    ChannelStore(JdbcClient db) {
        this.db = db;
    }

    public void purgedHere(String subject) {
        db.sql("""
                INSERT INTO global_erasure (subject, purged_here) VALUES (?, true)
                ON CONFLICT (subject) DO UPDATE SET purged_here = true""").param(subject).update();
        logErasure(subject);
    }

    /** Deletions this service has something to do about: a decided one, or a pending one it may still answer. */
    public List<String> waiting() {
        return db.sql("""
                SELECT subject FROM global_erasure
                WHERE platform_erased OR (platform_pending AND NOT purged_here) ORDER BY created_at""")
                .query(String.class).list();
    }

    /** Empty when the row is gone or another instance is working on it. */
    public Optional<Erasure> lock(String subject) {
        return db.sql("SELECT platform_erased, purged_here, answer FROM global_erasure WHERE subject = ? "
                        + "FOR UPDATE SKIP LOCKED").param(subject)
                .query((rs, i) -> new Erasure(rs.getBoolean(1), rs.getBoolean(2), rs.getString(3))).optional();
    }

    public void answered(String subject, String answer) {
        db.sql("UPDATE global_erasure SET answer = ? WHERE subject = ?").param(answer).param(subject).update();
    }

    public void finished(String subject) {
        db.sql("DELETE FROM global_erasure WHERE subject = ?").param(subject).update();
        logErasure(subject);
    }

    /** The erasures marked for replay, unmarked in the caller's transaction, which also queues them. */
    public List<String> claimReplays(int limit) {
        return db.sql("""
                        UPDATE global_erasure_log SET replay = false WHERE subject IN (SELECT subject
                            FROM global_erasure_log WHERE replay ORDER BY subject LIMIT ? FOR UPDATE SKIP LOCKED)
                        RETURNING subject""")
                .param(limit).query(String.class).list();
    }

    /** The pseudonymous id, kept to send the erasure again after a platform restore; the time of the last step. */
    private void logErasure(String subject) {
        db.sql("""
                INSERT INTO global_erasure_log (subject) VALUES (?)
                ON CONFLICT (subject) DO UPDATE SET erased_at = clock_timestamp()""").param(subject).update();
    }

    public void dropRestrictions(String subject) {
        db.sql("DELETE FROM global_restriction WHERE subject = ?").param(subject).update();
    }

    /** Events queued or kept for an erased person carry their data; only the answers about the erasure stay. */
    public void dropQueued(String subject) {
        db.sql("""
                DELETE FROM global_outbox WHERE event_type LIKE 'identity.%' AND payload->>'subject' = ?
                  AND event_type <> 'identity.account.erased' AND event_type NOT LIKE 'identity.erasure.%'""")
                .param(subject).update();
    }
}
