package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.CampaignStateMachine;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Campaign CRUD, approval and lifecycle. Every state change is recorded in mkt_campaign_event (append-only). */
@Service
public class CampaignService {
    public record CampaignView(UUID id, String name, String objective, String channel, String status, String approvalStatus,
                               List<String> services, List<String> cities, JsonNode audience, JsonNode creative,
                               String landingDeepLink, String startsAt, String endsAt, long budgetTotalTenge,
                               long budgetDailyTenge, String fundingSource, UUID partnerId, String failureReason,
                               String createdBy, String createdAt, String updatedAt) {}

    public record CampaignInput(String name, String objective, String channel, List<String> services, List<String> cities,
                                JsonNode audience, JsonNode creative, String landingDeepLink, OffsetDateTime startsAt,
                                OffsetDateTime endsAt, Long budgetTotalTenge, Long budgetDailyTenge, String fundingSource,
                                UUID partnerId) {}

    public record HistoryEntry(String action, String fromStatus, String toStatus, String note, String actor, String at) {}

    private static final String COLUMNS = """
            id, name, objective, channel, status, approval_status, array_to_string(services, ','), array_to_string(cities, ','),
            audience::text, creative::text, landing_deep_link, starts_at, ends_at, budget_total_tenge, budget_daily_tenge,
            funding_source, partner_id, failure_reason, created_by, created_at, updated_at""";

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;
    private final boolean fourEyes;

    CampaignService(JdbcClient jdbc, ObjectMapper mapper,
                    @org.springframework.beans.factory.annotation.Value("${zangar.marketing.four-eyes:false}") boolean fourEyes) {
        this.jdbc = jdbc;
        this.mapper = mapper;
        this.fourEyes = fourEyes;
    }

    private static List<String> split(String csv) {
        return csv == null || csv.isBlank() ? List.of() : List.of(csv.split(","));
    }

    private JsonNode json(String s) {
        return mapper.readTree(s == null ? "{}" : s);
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

    public CampaignView get(UUID id) {
        return jdbc.sql("SELECT " + COLUMNS + " FROM mkt_campaign WHERE id = :id").param("id", id).query((rs, n) -> map(rs)).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "campaign_not_found", "Campaign not found"));
    }

    public List<HistoryEntry> history(UUID id) {
        return jdbc.sql("SELECT action, from_status, to_status, note, actor_subject, created_at FROM mkt_campaign_event WHERE campaign_id = :id ORDER BY id")
                .param("id", id).query((rs, n) -> new HistoryEntry(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getObject(6, OffsetDateTime.class).toString())).list();
    }

    private void validate(CampaignInput in) {
        if (in.startsAt() != null && in.endsAt() != null && !in.endsAt().isAfter(in.startsAt())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The campaign period is invalid");
        }
        long total = in.budgetTotalTenge() == null ? 0 : in.budgetTotalTenge();
        long daily = in.budgetDailyTenge() == null ? 0 : in.budgetDailyTenge();
        if (total < 0 || daily < 0 || (total > 0 && daily > total)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_budget", "The campaign budget is invalid");
        }
        if ("partner".equals(in.fundingSource()) && in.partnerId() == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_funding", "A partner-funded campaign needs a partner");
        }
    }

    private String str(JsonNode n) {
        return n == null || n.isNull() ? "{}" : mapper.writeValueAsString(n);
    }

    @Transactional
    public CampaignView create(String actor, CampaignInput in) {
        validate(in);
        UUID id = UUID.randomUUID();
        write(id, in, true, actor);
        event(id, actor, "create", null, "DRAFT", null);
        return get(id);
    }

    @Transactional
    public CampaignView update(String actor, UUID id, CampaignInput in) {
        CampaignView cur = get(id);
        if (!CampaignStateMachine.editable(cur.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "campaign_not_editable", "Only a draft campaign can be edited");
        }
        validate(in);
        write(id, in, false, actor);
        // Editing invalidates a previous approval: the approved content must be the launched content.
        jdbc.sql("UPDATE mkt_campaign SET approval_status = 'not_submitted' WHERE id = :id AND approval_status <> 'not_submitted'").param("id", id).update();
        event(id, actor, "update", cur.status(), cur.status(), null);
        return get(id);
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
        try {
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
        } catch (org.springframework.dao.DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_campaign", "The campaign parameters are invalid");
        }
    }

    /** DRAFT -> pending approval. Content must be complete enough to review. */
    @Transactional
    public CampaignView submit(String actor, UUID id) {
        CampaignView c = get(id);
        if (!"DRAFT".equals(c.status())) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only a draft can be submitted");
        if (c.startsAt() == null || c.endsAt() == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "period_required", "Set the campaign period before approval");
        }
        jdbc.sql("UPDATE mkt_campaign SET approval_status = 'pending', updated_at = current_timestamp WHERE id = :id").param("id", id).update();
        event(id, actor, "submit", c.status(), c.status(), null);
        return get(id);
    }

    @Transactional
    public CampaignView review(String actor, UUID id, boolean approve, String note) {
        CampaignView c = get(id);
        if (!"pending".equals(c.approvalStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The campaign is not waiting for approval");
        }
        if (fourEyes && actor.equals(c.createdBy())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "four_eyes", "A campaign cannot be approved by its author");
        }
        jdbc.sql("UPDATE mkt_campaign SET approval_status = :s, updated_at = current_timestamp WHERE id = :id")
                .param("s", approve ? "approved" : "rejected").param("id", id).update();
        event(id, actor, approve ? "approve" : "reject", c.status(), c.status(), note);
        return get(id);
    }

    /** schedule | launch | pause | resume | complete | cancel | fail | archive. */
    @Transactional
    public CampaignView act(String actor, UUID id, String action, String note) {
        // Lock the row so two concurrent transitions cannot both pass the state check.
        jdbc.sql("SELECT id FROM mkt_campaign WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "campaign_not_found", "Campaign not found"));
        CampaignView c = get(id);
        String to;
        try {
            to = CampaignStateMachine.next(c.status(), action, c.approvalStatus());
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.NOT_FOUND, "unknown_action", "Unknown campaign action");
        } catch (IllegalStateException e) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", e.getMessage());
        }
        if ("schedule".equals(action) && (c.startsAt() == null || c.endsAt() == null)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "period_required", "Set the campaign period first");
        }
        if ("launch".equals(action) || "resume".equals(action)) {
            if (c.endsAt() != null && !OffsetDateTime.parse(c.endsAt()).isAfter(OffsetDateTime.now())) {
                throw new ApiException(HttpStatus.CONFLICT, "campaign_ended", "The campaign period has ended");
            }
        }
        jdbc.sql("UPDATE mkt_campaign SET status = :to, failure_reason = :reason, updated_at = current_timestamp WHERE id = :id")
                .param("to", to).param("reason", "fail".equals(action) ? note : null).param("id", id).update();
        event(id, actor, action, c.status(), to, note);
        return get(id);
    }

    /** A copy is always a fresh DRAFT that needs its own approval; partner, budget and creative are carried over. */
    @Transactional
    public CampaignView duplicate(String actor, UUID id) {
        CampaignView c = get(id);
        CampaignInput in = new CampaignInput(c.name() + " (copy)", c.objective(), c.channel(), c.services(), c.cities(), c.audience(),
                c.creative(), c.landingDeepLink(), null, null, c.budgetTotalTenge(), c.budgetDailyTenge(), c.fundingSource(), c.partnerId());
        CampaignView copy = create(actor, in);
        event(copy.id(), actor, "duplicate", null, "DRAFT", "from " + id);
        return get(copy.id());
    }

    private void event(UUID id, String actor, String action, String from, String to, String note) {
        jdbc.sql("INSERT INTO mkt_campaign_event (campaign_id, actor_subject, action, from_status, to_status, note) VALUES (:c, :a, :ac, :f, :t, :n)")
                .param("c", id).param("a", actor).param("ac", action).param("f", from).param("t", to)
                .param("n", note == null ? null : note.substring(0, Math.min(note.length(), 300))).update();
    }
}
