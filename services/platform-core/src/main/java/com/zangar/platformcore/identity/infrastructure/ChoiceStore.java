package com.zangar.platformcore.identity.infrastructure;

import com.zangar.platformcore.identity.domain.Choice;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import org.springframework.jdbc.core.JdbcTemplate;

/** {@code identity_choice}: the append-only acts and their merged result. */
public class ChoiceStore {
    /** The merged value of one (kind, scope, name). */
    public record Effective(Choice.Kind kind, String scope, String name, boolean allowed) { }

    private final JdbcTemplate jdbc;

    public ChoiceStore(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** The same act reported again, for instance by a re-synchronisation, adds nothing. */
    public void append(String source, Choice choice, Instant reportedAt) {
        Timestamp actAt = choice.actAt() == null ? null : Timestamp.from(choice.actAt());
        jdbc.update("""
                INSERT INTO identity_choice (source, subject, kind, scope, name, allowed, act_at, effective_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING""",
                source, choice.subject(), choice.kind().code(), choice.scope(), choice.name(), choice.allowed(),
                actAt, actAt == null ? Timestamp.from(reportedAt) : actAt);
    }

    public List<Effective> effective(String subject) {
        return jdbc.query("""
                SELECT kind, scope, name, max(act_at) FILTER (WHERE allowed),
                    max(effective_at) FILTER (WHERE NOT allowed)
                FROM identity_choice WHERE subject = ? GROUP BY kind, scope, name ORDER BY kind, scope, name""",
                (rs, i) -> {
                    Choice.Kind kind = Choice.Kind.valueOf(rs.getString(1).toUpperCase(Locale.ROOT));
                    return new Effective(kind, rs.getString(2), rs.getString(3),
                            kind.resolve(instant(rs.getTimestamp(4)), instant(rs.getTimestamp(5))));
                }, subject);
    }

    private static Instant instant(Timestamp time) {
        return time == null ? null : time.toInstant();
    }

    /** Consent history moves to pseudonymous evidence; notification facts go. The erasure marker must exist. */
    public void erase(String subject) {
        jdbc.update("""
                INSERT INTO identity_consent_evidence (id, subject_hash, source, audience, channel, granted, act_at,
                    recorded_at)
                SELECT id, identity_subject_hash(subject), source, scope, name, allowed, act_at, recorded_at
                FROM identity_choice WHERE subject = ? AND kind = 'consent'""", subject);
        jdbc.update("DELETE FROM identity_choice WHERE subject = ?", subject);
    }

    public int purgeEvidence(long olderThanSeconds) {
        return jdbc.update("DELETE FROM identity_consent_evidence WHERE archived_at < clock_timestamp() "
                + "- ? * interval '1 second'", olderThanSeconds);
    }
}
