package com.zangar.homeservices.account.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Append-only acceptance records; the subject is always the token subject. */
@Repository
public class LegalAcceptanceRepository {
    public record Accepted(String document, String version, String acceptedAt) {}

    private final JdbcClient jdbc;

    LegalAcceptanceRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Newest first. */
    public List<Accepted> of(String subject) {
        return jdbc.sql("SELECT document, version, accepted_at FROM legal_acceptance WHERE subject = :s ORDER BY accepted_at DESC")
                .param("s", subject)
                .query((rs, n) -> new Accepted(rs.getString(1), rs.getString(2),
                        rs.getObject(3, OffsetDateTime.class).toInstant().toString()))
                .list();
    }

    /** A repeat keeps the first time. */
    public void accept(String subject, String document, String version) {
        jdbc.sql("INSERT INTO legal_acceptance(subject, document, version) VALUES (:s, :d, :v) ON CONFLICT DO NOTHING")
                .param("s", subject).param("d", document).param("v", version).update();
    }
}
