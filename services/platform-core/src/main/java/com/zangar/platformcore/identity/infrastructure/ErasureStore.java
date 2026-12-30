package com.zangar.platformcore.identity.infrastructure;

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
