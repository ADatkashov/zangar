package com.zangar.platformcore.identity.infrastructure;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import org.springframework.jdbc.core.JdbcTemplate;

/** Erasure markers, the domains' acknowledgements and the reach into the stage 5 staging copy. */
public class ErasureStore {
    private final JdbcTemplate jdbc;

    public ErasureStore(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public boolean erased(String subject) {
        return jdbc.queryForObject("SELECT EXISTS (SELECT 1 FROM identity_erasure WHERE subject_hash = "
                + "identity_subject_hash(?))", Boolean.class, subject);
    }

    public void mark(String subject, String requestedBy) {
        jdbc.update("INSERT INTO identity_erasure (subject_hash, requested_by) VALUES (identity_subject_hash(?), ?) "
                + "ON CONFLICT DO NOTHING", subject, requestedBy);
    }

    public boolean requested(String subject) {
        return jdbc.queryForObject("SELECT EXISTS (SELECT 1 FROM identity_erasure_request WHERE subject_hash = "
                + "identity_subject_hash(?))", Boolean.class, subject);
    }

    public void request(String subject, String requestedBy) {
        jdbc.update("INSERT INTO identity_erasure_request (subject_hash, subject, requested_by) "
                + "VALUES (identity_subject_hash(?), ?, ?) ON CONFLICT DO NOTHING", subject, subject, requestedBy);
    }

    public String requestedBy(String subject) {
        return jdbc.queryForObject("SELECT requested_by FROM identity_erasure_request WHERE subject_hash = "
                + "identity_subject_hash(?)", String.class, subject);
    }

    /** The newest answer of a domain counts; of two equally new ones the refusal. */
    public void answer(String subject, String domain, String answer, String reason, Instant at) {
        jdbc.update("""
                INSERT INTO identity_erasure_answer AS a (subject_hash, domain, answer, reason, answered_at)
                VALUES (identity_subject_hash(?), ?, ?, ?, ?) ON CONFLICT (subject_hash, domain) DO UPDATE
                SET answer = excluded.answer, reason = excluded.reason, answered_at = excluded.answered_at
                WHERE excluded.answered_at > a.answered_at
                    OR (excluded.answered_at = a.answered_at AND excluded.answer = 'blocked')""",
                subject, domain, answer, reason, Timestamp.from(at));
    }

    public Set<String> answered(String subject, String answer) {
        return new LinkedHashSet<>(jdbc.queryForList("SELECT domain FROM identity_erasure_answer WHERE subject_hash "
                + "= identity_subject_hash(?) AND answer = ? ORDER BY domain", String.class, subject, answer));
    }

    public void state(String subject, Set<String> waitingFor, Set<String> blockedBy) {
        jdbc.update("UPDATE identity_erasure_request SET waiting_for = ?, blocked_by = ? WHERE subject_hash = "
                + "identity_subject_hash(?)", String.join(",", waitingFor), String.join(",", blockedBy), subject);
    }

    public List<String> pendingSubjects() {
        return jdbc.queryForList("SELECT subject FROM identity_erasure_request ORDER BY subject_hash", String.class);
    }

    /** The request and its answers leave once the erasure is done. */
    public void close(String subject) {
        jdbc.update("DELETE FROM identity_erasure_request WHERE subject_hash = identity_subject_hash(?)", subject);
    }

    public long pending() {
        return jdbc.queryForObject("SELECT count(*) FROM identity_erasure_request", Long.class);
    }

    public long blocked() {
        return jdbc.queryForObject("SELECT count(*) FROM identity_erasure_request WHERE blocked_by <> ''",
                Long.class);
    }

    public void acknowledge(String subject, String domain) {
        jdbc.update("INSERT INTO identity_erasure_ack (subject_hash, domain) VALUES (identity_subject_hash(?), ?) "
                + "ON CONFLICT DO NOTHING", subject, domain);
    }

    /** Erasures at least one of these domains has not confirmed. */
    public long unacknowledged(Set<String> domains) {
        return jdbc.queryForObject("""
                SELECT count(*) FROM identity_erasure e WHERE EXISTS (SELECT 1 FROM unnest(string_to_array(?, ',')) d
                    WHERE NOT EXISTS (SELECT 1 FROM identity_erasure_ack a
                        WHERE a.subject_hash = e.subject_hash AND a.domain = d))""",
                Long.class, String.join(",", domains));
    }

    /** Rows still held for an erased person; anything but zero is a defect. */
    public long residual() {
        return jdbc.queryForObject("""
                SELECT (SELECT count(*) FROM identity_record r JOIN identity_erasure e
                            ON e.subject_hash = identity_subject_hash(r.subject))
                    + (SELECT count(*) FROM identity_choice c JOIN identity_erasure e
                            ON e.subject_hash = identity_subject_hash(c.subject))""", Long.class);
    }

    public int eraseCopy() {
        return jdbc.queryForObject("SELECT identity_copy_erase()", Integer.class);
    }

    public int expireCopy(long maxAgeSeconds) {
        return jdbc.queryForObject("SELECT identity_copy_expire(? * interval '1 second')", Integer.class,
                maxAgeSeconds);
    }
}
