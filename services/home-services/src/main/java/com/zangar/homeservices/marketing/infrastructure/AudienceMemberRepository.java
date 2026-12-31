package com.zangar.homeservices.marketing.infrastructure;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.domain.Audience;

/** Members of an audience whose work another service owns: account, direction and city, nothing else. */
@Repository
public class AudienceMemberRepository {
    private final JdbcClient jdbc;

    AudienceMemberRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void save(Audience audience, String subject, String direction, String city) {
        jdbc.sql("""
                INSERT INTO mkt_audience_member (subject, audience, direction, city) VALUES (:s, :a, :d, :c)
                ON CONFLICT (subject, audience, direction) DO UPDATE SET city = :c, updated_at = current_timestamp
                """).param("s", subject).param("a", audience.name()).param("d", direction).param("c", city).update();
    }

    public void delete(Audience audience, String subject) {
        jdbc.sql("DELETE FROM mkt_audience_member WHERE subject = :s AND audience = :a")
                .param("s", subject).param("a", audience.name()).update();
    }

    /** A member who is active and agreed to marketing push as this audience. */
    public boolean consentedMember(Audience audience, String subject) {
        return jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM mkt_audience_member m JOIN mkt_audience_consent k
                    ON k.subject = m.subject AND k.audience = m.audience AND k.channel = 'push' AND k.granted
                    WHERE m.subject = :s AND m.audience = :a AND m.status = 'active')
                """).param("s", subject).param("a", audience.name()).query(Boolean.class).single();
    }
}
