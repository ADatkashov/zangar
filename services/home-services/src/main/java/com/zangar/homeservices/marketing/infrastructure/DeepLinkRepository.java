package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.DeepLinkModels.Counts;
import com.zangar.homeservices.marketing.application.DeepLinkModels.Link;
import com.zangar.homeservices.marketing.application.DeepLinkModels.LinkInput;
import com.zangar.homeservices.marketing.application.DeepLinkModels.Utm;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class DeepLinkRepository {
    private static final String COLUMNS = "SELECT code, target, target_ref, vertical, city, campaign_id, utm_source, utm_medium, "
            + "utm_campaign, utm_content, active, expires_at, created_at FROM mkt_deep_link ";

    private final JdbcClient jdbc;

    DeepLinkRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** False when the code is taken. */
    public boolean insert(LinkInput in, String actor) {
        return jdbc.sql("""
                INSERT INTO mkt_deep_link (code, target, target_ref, vertical, city, campaign_id, utm_source, utm_medium,
                                           utm_campaign, utm_content, expires_at, created_by)
                VALUES (:code, :target, :ref, :vertical, :city, :campaign, :source, :medium, :utmCampaign, :content, :expires, :actor)
                ON CONFLICT (code) DO NOTHING""")
                .param("code", in.code()).param("target", in.target()).param("ref", in.targetRef(), Types.VARCHAR)
                .param("vertical", in.vertical()).param("city", in.city(), Types.VARCHAR)
                .param("campaign", in.campaignId(), Types.OTHER).param("source", in.utm().source()).param("medium", in.utm().medium())
                .param("utmCampaign", in.utm().campaign(), Types.VARCHAR).param("content", in.utm().content(), Types.VARCHAR)
                .param("expires", in.expiresAt(), Types.TIMESTAMP_WITH_TIMEZONE).param("actor", actor).update() == 1;
    }

    public boolean campaignExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM mkt_campaign WHERE id = :id").param("id", id).query(Long.class).single() == 1;
    }

    public boolean cityExists(String slug) {
        return jdbc.sql("SELECT count(*) FROM city WHERE slug = :s").param("s", slug).query(Long.class).single() == 1;
    }

    /** Empty when there is no such vertical. */
    public Optional<Boolean> verticalEnabled(String code) {
        return jdbc.sql("SELECT enabled FROM vertical WHERE code = :c").param("c", code).query(Boolean.class).optional();
    }

    public Optional<Link> find(String code) {
        return jdbc.sql(COLUMNS + "WHERE code = :c").param("c", code).query((rs, n) -> map(rs)).optional();
    }

    public List<Link> newest(int limit) {
        return jdbc.sql(COLUMNS + "ORDER BY created_at DESC, code LIMIT :n").param("n", limit).query((rs, n) -> map(rs)).list();
    }

    public Map<String, Counts> counts() {
        return jdbc.sql("""
                SELECT code, coalesce(sum(hits) FILTER (WHERE kind = 'open'), 0) AS opens,
                       coalesce(sum(hits) FILTER (WHERE kind = 'install'), 0) AS installs
                  FROM mkt_deep_link_daily GROUP BY code""")
                .query((rs, n) -> Map.entry(rs.getString("code"), new Counts(rs.getLong("opens"), rs.getLong("installs")))).list()
                .stream().collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    public boolean deactivate(String code) {
        return jdbc.sql("UPDATE mkt_deep_link SET active = false WHERE code = :c").param("c", code).update() == 1;
    }

    public void count(String code, LocalDate day, String platform, String kind) {
        jdbc.sql("""
                INSERT INTO mkt_deep_link_daily (code, day, platform, kind) VALUES (:c, :d, :p, :k)
                ON CONFLICT (code, day, platform, kind) DO UPDATE SET hits = mkt_deep_link_daily.hits + 1""")
                .param("c", code).param("d", day).param("p", platform).param("k", kind).update();
    }

    private static Link map(ResultSet rs) throws SQLException {
        return new Link(rs.getString("code"), rs.getString("target"), rs.getString("target_ref"), rs.getString("vertical"),
                rs.getString("city"), rs.getObject("campaign_id", UUID.class),
                new Utm(rs.getString("utm_source"), rs.getString("utm_medium"), rs.getString("utm_campaign"), rs.getString("utm_content")),
                rs.getBoolean("active"), rs.getObject("expires_at", OffsetDateTime.class), rs.getObject("created_at", OffsetDateTime.class));
    }
}
