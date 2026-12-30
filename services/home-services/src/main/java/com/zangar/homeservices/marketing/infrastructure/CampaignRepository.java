package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignInput;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignModels.HistoryEntry;

/** Campaigns and their append-only history (mkt_campaign, mkt_campaign_event). */
@Repository
public class CampaignRepository {
    private static final String COLUMNS = """
            id, name, objective, channel, status, approval_status, array_to_string(services, ','), array_to_string(cities, ','),
            audience::text, creative::text, landing_deep_link, starts_at, ends_at, budget_total_tenge, budget_daily_tenge,
            funding_source, partner_id, failure_reason, created_by, created_at, updated_at""";

    /** A scheduled campaign whose period has started. */
    public record Due(UUID id, String channel) {}

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    CampaignRepository(JdbcClient jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    private static List<String> split(String csv) {
        return csv == null || csv.isBlank() ? List.of() : List.of(csv.split(","));
    }

    private JsonNode json(String s) {
        return mapper.readTree(s == null ? "{}" : s);
    }

    private String str(JsonNode n) {
        return n == null || n.isNull() ? "{}" : mapper.writeValueAsString(n);
    }

    private CampaignView map(java.sql.ResultSet rs) throws java.sql.SQLException {
        OffsetDateTime s = rs.getObject(12, OffsetDateTime.class);
        OffsetDateTime e = rs.getObject(13, OffsetDateTime.class);
        return new CampaignView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), split(rs.getString(7)), split(rs.getString(8)), json(rs.getString(9)), json(rs.getString(10)),
                rs.getString(11), s == null ? null : s.toString(), e == null ? null : e.toString(), rs.getLong(14), rs.getLong(15),
                rs.getString(16), rs.getObject(17, UUID.class), rs.getString(18), rs.getString(19),
                rs.getObject(20, OffsetDateTime.class).toString(), rs.getObject(21, OffsetDateTime.class).toString());
    }

    public List<CampaignView> list(String status, UUID partnerId) {
        StringBuilder sql = new StringBuilder("SELECT " + COLUMNS + " FROM mkt_campaign WHERE true");
        if (status != null) sql.append(" AND status = :status");
        if (partnerId != null) sql.append(" AND partner_id = :partner");
        sql.append(" ORDER BY created_at DESC, id LIMIT 300");
        var spec = jdbc.sql(sql.toString());
        if (status != null) spec = spec.param("status", status);
        if (partnerId != null) spec = spec.param("partner", partnerId);
        return spec.query((rs, n) -> map(rs)).list();
    }

    public Optional<CampaignView> find(UUID id) {
        return jdbc.sql("SELECT " + COLUMNS + " FROM mkt_campaign WHERE id = :id").param("id", id).query((rs, n) -> map(rs)).optional();
    }

    public boolean exists(UUID id) {
        return jdbc.sql("SELECT 1 FROM mkt_campaign WHERE id = :id").param("id", id).query(Integer.class).optional().isPresent();
    }

    public List<HistoryEntry> history(UUID id) {
        return jdbc.sql("SELECT action, from_status, to_status, note, actor_subject, created_at FROM mkt_campaign_event WHERE campaign_id = :id ORDER BY id")
                .param("id", id).query((rs, n) -> new HistoryEntry(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getObject(6, OffsetDateTime.class).toString())).list();
    }

    public void insert(UUID id, CampaignInput in, String actor) {
        write(id, in, true, actor);
    }

    public void update(UUID id, CampaignInput in, String actor) {
        write(id, in, false, actor);
    }

    private void write(UUID id, CampaignInput in, boolean insert, String actor) {
        String sql = insert ? """
                INSERT INTO mkt_campaign (id, name, objective, channel, services, cities, audience, creative, landing_deep_link,
                    starts_at, ends_at, budget_total_tenge, budget_daily_tenge, funding_source, partner_id, created_by)
                VALUES (:id, :name, :obj, :ch, string_to_array(:services, ','), string_to_array(:cities, ','), CAST(:aud AS jsonb),
                    CAST(:cre AS jsonb), :link, :starts, :ends, :total, :daily, :fs, :partner, :actor)"""
                : """
                UPDATE mkt_campaign SET name = :name, objective = :obj, channel = :ch, services = string_to_array(:services, ','),
                    cities = string_to_array(:cities, ','), audience = CAST(:aud AS jsonb), creative = CAST(:cre AS jsonb),
                    landing_deep_link = :link, starts_at = :starts, ends_at = :ends, budget_total_tenge = :total,
                    budget_daily_tenge = :daily, funding_source = :fs, partner_id = :partner, updated_at = current_timestamp
                WHERE id = :id""";
        jdbc.sql(sql).param("id", id).param("name", in.name() == null ? "" : in.name().strip()).param("obj", in.objective())
                .param("ch", in.channel())
                .param("services", in.services() == null || in.services().isEmpty() ? "home-services" : String.join(",", in.services()))
                .param("cities", in.cities() == null || in.cities().isEmpty() ? "" : String.join(",", in.cities()))
                .param("aud", str(in.audience())).param("cre", str(in.creative())).param("link", in.landingDeepLink())
                .param("starts", in.startsAt()).param("ends", in.endsAt())
                .param("total", in.budgetTotalTenge() == null ? 0L : in.budgetTotalTenge())
                .param("daily", in.budgetDailyTenge() == null ? 0L : in.budgetDailyTenge())
                .param("fs", in.fundingSource() == null ? "platform" : in.fundingSource()).param("partner", in.partnerId())
                .param("actor", actor).update();
    }

    public void resetApproval(UUID id) {
        jdbc.sql("UPDATE mkt_campaign SET approval_status = 'not_submitted' WHERE id = :id AND approval_status <> 'not_submitted'").param("id", id).update();
    }

    public void markPending(UUID id) {
        jdbc.sql("UPDATE mkt_campaign SET approval_status = 'pending', updated_at = current_timestamp WHERE id = :id").param("id", id).update();
    }

    public void setApproval(UUID id, String approvalStatus) {
        jdbc.sql("UPDATE mkt_campaign SET approval_status = :s, updated_at = current_timestamp WHERE id = :id")
                .param("s", approvalStatus).param("id", id).update();
    }

    /** Row lock so two concurrent transitions cannot both pass the state check. */
    public Optional<UUID> lock(UUID id) {
        return jdbc.sql("SELECT id FROM mkt_campaign WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional();
    }

    public void setStatus(UUID id, String status, String failureReason) {
        jdbc.sql("UPDATE mkt_campaign SET status = :to, failure_reason = :reason, updated_at = current_timestamp WHERE id = :id")
                .param("to", status).param("reason", failureReason).param("id", id).update();
    }

    public void addEvent(UUID id, String actor, String action, String from, String to, String note) {
        jdbc.sql("INSERT INTO mkt_campaign_event (campaign_id, actor_subject, action, from_status, to_status, note) VALUES (:c, :a, :ac, :f, :t, :n)")
                .param("c", id).param("a", actor).param("ac", action).param("f", from).param("t", to)
                .param("n", note == null ? null : note.substring(0, Math.min(note.length(), 300))).update();
    }

    public List<Due> dueForLaunch() {
        return jdbc.sql("SELECT id, channel FROM mkt_campaign WHERE status = 'SCHEDULED' AND approval_status = 'approved' AND starts_at <= now() AND (ends_at IS NULL OR ends_at > now()) ORDER BY starts_at LIMIT 50")
                .query((rs, n) -> new Due(rs.getObject(1, UUID.class), rs.getString(2))).list();
    }

    public List<UUID> ended() {
        return jdbc.sql("SELECT id FROM mkt_campaign WHERE status IN ('ACTIVE', 'PAUSED') AND ends_at IS NOT NULL AND ends_at <= now() ORDER BY ends_at LIMIT 50")
                .query(UUID.class).list();
    }

    public List<Due> activeUnder(Collection<String> channels) {
        return jdbc.sql("SELECT id, channel FROM mkt_campaign WHERE status = 'ACTIVE' AND channel IN (:c) ORDER BY id")
                .param("c", channels)
                .query((rs, n) -> new Due(rs.getObject(1, UUID.class), rs.getString(2))).list();
    }

    public List<UUID> activePush() {
        return jdbc.sql("SELECT id FROM mkt_campaign WHERE status = 'ACTIVE' AND approval_status = 'approved' AND channel = 'push' AND audience->>'automation' IS DISTINCT FROM 'true' LIMIT 20")
                .query(UUID.class).list();
    }
}
