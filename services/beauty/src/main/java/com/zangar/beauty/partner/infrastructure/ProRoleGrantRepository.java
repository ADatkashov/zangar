package com.zangar.beauty.partner.infrastructure;

import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class ProRoleGrantRepository {
    /** The account is still linked to an active, unrestricted specialist of an active, unsuspended salon. */
    private static final String ELIGIBLE = """
            EXISTS (SELECT 1 FROM specialist s JOIN partner p ON p.id = s.partner_id
                    WHERE s.id = g.specialist_id AND s.subject = g.subject AND s.active AND NOT s.restricted
                      AND p.active AND p.suspended_at IS NULL)""";

    public record Claim(String subject, UUID specialistId, UUID partnerId) {}

    private final JdbcClient jdbc;

    ProRoleGrantRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void request(String subject, UUID specialistId, Instant now) {
        jdbc.sql("""
                        INSERT INTO pro_role_grant (subject, specialist_id, status, next_attempt_at, created_at)
                        VALUES (:subject, :specialist, 'pending', :now, :now)
                        ON CONFLICT (subject) DO UPDATE SET specialist_id = excluded.specialist_id, status = 'pending',
                            attempts = 0, next_attempt_at = excluded.next_attempt_at, granted_at = NULL
                        """)
                .param("subject", subject).param("specialist", specialistId).param("now", now.atOffset(ZoneOffset.UTC))
                .update();
    }

    public Optional<String> status(String subject) {
        return jdbc.sql("SELECT status FROM pro_role_grant WHERE subject = :subject")
                .param("subject", subject).query(String.class).optional();
    }

    /** Takes one attempt: counts it and pushes the next one out with exponential backoff, capped at an hour. */
    public Optional<Claim> claim(String subject, Instant now) {
        return jdbc.sql("""
                        UPDATE pro_role_grant g SET attempts = g.attempts + 1,
                            next_attempt_at = CAST(:now AS timestamptz)
                                + least(3600, 30 * power(2, least(g.attempts, 10))) * interval '1 second'
                        WHERE g.subject = :subject AND g.status = 'pending' AND city_open(g.city_id) AND %s
                        RETURNING g.subject, g.specialist_id,
                            (SELECT partner_id FROM specialist WHERE id = g.specialist_id) AS partner_id
                        """.formatted(ELIGIBLE))
                .param("subject", subject).param("now", now.atOffset(ZoneOffset.UTC))
                .query((rs, i) -> new Claim(rs.getString("subject"), rs.getObject("specialist_id", UUID.class),
                        rs.getObject("partner_id", UUID.class)))
                .optional();
    }

    public List<String> due(Instant now, int limit) {
        return jdbc.sql("""
                        SELECT g.subject FROM pro_role_grant g
                        WHERE g.status = 'pending' AND city_open(g.city_id) AND g.next_attempt_at <= :now AND %s
                        ORDER BY g.next_attempt_at LIMIT :limit
                        """.formatted(ELIGIBLE))
                .param("now", now.atOffset(ZoneOffset.UTC)).param("limit", limit)
                .query(String.class).list();
    }

    /** A request whose account was unlinked meanwhile is dropped; it must not be granted later. */
    public void cancelUnlinked() {
        jdbc.sql("""
                UPDATE pro_role_grant g SET status = 'cancelled' WHERE g.status = 'pending' AND city_open(g.city_id)
                  AND NOT EXISTS (SELECT 1 FROM specialist s WHERE s.id = g.specialist_id AND s.subject = g.subject)
                """).update();
    }

    public boolean markGranted(String subject, Instant now) {
        return jdbc.sql("""
                        UPDATE pro_role_grant SET status = 'granted', granted_at = :now
                        WHERE subject = :subject AND status = 'pending'
                        """)
                .param("subject", subject).param("now", now.atOffset(ZoneOffset.UTC)).update() == 1;
    }
}
