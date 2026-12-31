package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.shared.GlobalSwitches;
import java.sql.ResultSet;
import java.sql.SQLException;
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
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.domain.SegmentRule;

/** Stored segments and the audience queries over real customer data. */
@Repository
public class SegmentRepository {
    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    private final GlobalSwitches switches;

    SegmentRepository(JdbcClient jdbc, ObjectMapper mapper, GlobalSwitches switches) {
        this.switches = switches;
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public void insert(UUID id, Audience audience, String name, String rule, String actor) {
        jdbc.sql("INSERT INTO mkt_segment (id, audience, name, rule, created_by) VALUES (:id, :aud, :n, CAST(:r AS jsonb), :a)")
                .param("id", id).param("aud", audience.name()).param("n", name).param("r", rule).param("a", actor).update();
    }

    public Optional<SegmentView> find(UUID id) {
        return jdbc.sql("SELECT id, name, rule::text, active, created_at, audience FROM mkt_segment WHERE id = :id").param("id", id)
                .query((rs, n) -> map(rs)).optional();
    }

    public List<SegmentView> list() {
        return jdbc.sql("SELECT id, name, rule::text, active, created_at, audience FROM mkt_segment ORDER BY created_at DESC LIMIT 200")
                .query((rs, n) -> map(rs)).list();
    }

    public int deactivate(UUID id) {
        return jdbc.sql("UPDATE mkt_segment SET active = false, updated_at = current_timestamp WHERE id = :id").param("id", id).update();
    }

    public long size(Audience audience, SegmentRule.Compiled c) {
        return count(audience, c, "");
    }

    /** Of the segment, who agreed to marketing push as this audience and has push switched on. */
    public long pushReachable(Audience audience, SegmentRule.Compiled c) {
        return count(audience, c, " AND " + AudienceQueries.consented(audience, switches) + " AND " + AudienceQueries.pushOn(audience));
    }

    /** Of the reachable, who has a device registered by this audience's app. */
    public long withDevice(Audience audience, SegmentRule.Compiled c) {
        return count(audience, c, " AND " + AudienceQueries.consented(audience, switches) + " AND " + AudienceQueries.pushOn(audience)
                + " AND EXISTS (SELECT 1 FROM notification_device d WHERE d.subject = u.subject AND d.app = '" + audience.app() + "')");
    }

    private long count(Audience audience, SegmentRule.Compiled c, String also) {
        return jdbc.sql(universe(audience) + "SELECT count(DISTINCT u.subject) FROM u WHERE (" + c.where() + ")" + also)
                .params(new HashMap<>(c.params())).query(Long.class).single();
    }

    public List<String> pushAudience(Audience audience, SegmentRule.Compiled c, int limit, UUID excludeHandledInCampaign) {
        return jdbc.sql(universe(audience) + "SELECT DISTINCT u.subject FROM u WHERE (" + c.where() + ")"
                + " AND " + AudienceQueries.consented(audience, switches) + " AND " + AudienceQueries.pushOn(audience)
                + " AND NOT EXISTS (SELECT 1 FROM mkt_push_send x WHERE x.campaign_id = :xcampaign AND x.subject = u.subject)"
                + " ORDER BY u.subject LIMIT " + Math.min(Math.max(limit, 0), 100_000))
                .params(withExclusion(c.params(), excludeHandledInCampaign)).query(String.class).list();
    }

    private static String universe(Audience audience) {
        return "WITH u AS (" + AudienceQueries.people(audience) + ") ";
    }

    private static Map<String, Object> withExclusion(Map<String, Object> params, UUID campaign) {
        Map<String, Object> all = new HashMap<>(params);
        all.put("xcampaign", campaign);
        return all;
    }

    private SegmentView map(ResultSet rs) throws SQLException {
        return new SegmentView(rs.getObject(1, UUID.class), rs.getString(2), mapper.readTree(rs.getString(3)), rs.getBoolean(4),
                rs.getObject(5, OffsetDateTime.class).toString(), Audience.valueOf(rs.getString(6)));
    }
}
