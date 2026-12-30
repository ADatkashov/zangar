package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.shared.GlobalSwitches;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.application.SegmentModels.SegmentView;
import com.zangar.homeservices.marketing.domain.SegmentRule;

/** Stored segments and the audience queries over real customer data. */
@Repository
public class SegmentRepository {
    private static final String UNIVERSE = """
            WITH u AS (
                SELECT s.subject, coalesce(o.n, 0) AS orders_completed, p.city,
                       CASE WHEN o.last_at IS NULL THEN NULL
                            ELSE floor(extract(epoch FROM (now() - o.last_at)) / 86400)::int END AS days_since_last_order
                FROM (SELECT subject FROM user_profile UNION SELECT consumer_subject FROM booking_request) s
                LEFT JOIN user_profile p ON p.subject = s.subject
                LEFT JOIN (SELECT consumer_subject, count(*) AS n, max(slot_start) AS last_at
                           FROM booking_request WHERE status = 'completed' GROUP BY consumer_subject) o ON o.consumer_subject = s.subject
            )
            """;

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    private final GlobalSwitches switches;

    SegmentRepository(JdbcClient jdbc, ObjectMapper mapper, GlobalSwitches switches) {
        this.switches = switches;
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public void insert(UUID id, String name, String rule, String actor) {
        jdbc.sql("INSERT INTO mkt_segment (id, name, rule, created_by) VALUES (:id, :n, CAST(:r AS jsonb), :a)")
                .param("id", id).param("n", name).param("r", rule).param("a", actor).update();
    }

    public Optional<SegmentView> find(UUID id) {
        return jdbc.sql("SELECT id, name, rule::text, active, created_at FROM mkt_segment WHERE id = :id").param("id", id)
                .query((rs, n) -> map(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getBoolean(4), rs.getObject(5, OffsetDateTime.class)))
                .optional();
    }

    public List<SegmentView> list() {
        return jdbc.sql("SELECT id, name, rule::text, active, created_at FROM mkt_segment ORDER BY created_at DESC LIMIT 200")
                .query((rs, n) -> map(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getBoolean(4), rs.getObject(5, OffsetDateTime.class))).list();
    }

    public int deactivate(UUID id) {
        return jdbc.sql("UPDATE mkt_segment SET active = false, updated_at = current_timestamp WHERE id = :id").param("id", id).update();
    }

    public long size(SegmentRule.Compiled c) {
        Map<String, Object> params = new HashMap<>(c.params());
        return jdbc.sql(UNIVERSE + "SELECT count(*) FROM u WHERE " + c.where()).params(params).query(Long.class).single();
    }

    public long pushReachable(SegmentRule.Compiled c) {
        Map<String, Object> params = new HashMap<>(c.params());
        return jdbc.sql(UNIVERSE + "SELECT count(*) FROM u WHERE " + c.where()
                + " AND EXISTS (SELECT 1 FROM mkt_consent k WHERE k.subject = u.subject AND k.channel = 'push' AND k.granted"
                + " AND home_consent_allowed(k.subject, 'push')" + switches.marketingHold("k.subject") + ")")
                .params(params).query(Long.class).single();
    }

    public List<String> pushAudience(SegmentRule.Compiled c, int limit, UUID excludeHandledInCampaign) {
        return jdbc.sql(UNIVERSE + "SELECT u.subject FROM u WHERE " + c.where()
                + " AND EXISTS (SELECT 1 FROM mkt_consent k WHERE k.subject = u.subject AND k.channel = 'push' AND k.granted"
                + " AND home_consent_allowed(k.subject, 'push')" + switches.marketingHold("k.subject") + ")"
                + " AND NOT EXISTS (SELECT 1 FROM mkt_push_send x WHERE x.campaign_id = :xcampaign AND x.subject = u.subject)"
                + " ORDER BY u.subject LIMIT " + Math.min(Math.max(limit, 0), 100_000))
                .params(withExclusion(c.params(), excludeHandledInCampaign)).query(String.class).list();
    }

    private static Map<String, Object> withExclusion(Map<String, Object> params, UUID campaign) {
        Map<String, Object> all = new HashMap<>(params);
        all.put("xcampaign", campaign);
        return all;
    }

    private SegmentView map(UUID id, String name, String rule, boolean active, OffsetDateTime at) {
        return new SegmentView(id, name, mapper.readTree(rule), active, at.toString());
    }
}
