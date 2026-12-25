package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.domain.AutonomyPolicy;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/**
 * Approval Center. The backend derives kind and spend from the stored campaign (a requester cannot understate them), re-checks the
 * autonomy policy at request, approval and execution time, and keeps approved parameters immutable (DB trigger). Autopilot execution
 * is not implemented: every request waits for a human.
 */
@Service
public class AiApprovalService {
    private static final Set<String> EXTERNAL_CHANNELS = Set.of("google_ads", "meta_ads", "tiktok_ads", "influencer");
    private static final Duration TTL = Duration.ofHours(48);

    public record Approval(UUID id, String actionType, String kind, String status, UUID campaignId, long spendTenge, String rationale,
                           String requestedBy, String decidedBy, String decisionNote, String failureCode, String expiresAt, String createdAt) {}

    private final JdbcClient jdbc;
    private final MarketingFlags flags;
    private final CampaignService campaigns;
    private final AiMarketingService ai;
    private final ObjectMapper mapper;
    private final boolean fourEyes;

    public AiApprovalService(JdbcClient jdbc, MarketingFlags flags, CampaignService campaigns, AiMarketingService ai, ObjectMapper mapper,
                             @Value("${zangar.marketing.four-eyes:false}") boolean fourEyes) {
        this.jdbc = jdbc;
        this.flags = flags;
        this.campaigns = campaigns;
        this.ai = ai;
        this.mapper = mapper;
        this.fourEyes = fourEyes;
    }

    private static final String COLS = "id, action_type, kind, status, params->>'campaignId', spend_tenge, rationale, requested_by, decided_by, "
            + "decision_note, failure_code, expires_at, created_at";

    private Approval map(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new Approval(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), UUID.fromString(rs.getString(5)),
                rs.getLong(6), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10), rs.getString(11),
                rs.getObject(12, OffsetDateTime.class).toString(), rs.getObject(13, OffsetDateTime.class).toString());
    }

    public List<Approval> list(String status) {
        expireDue();
        return jdbc.sql("SELECT " + COLS + " FROM mkt_ai_approval WHERE (CAST(:s AS text) IS NULL OR status = :s) ORDER BY created_at DESC LIMIT 200")
                .param("s", status).query((rs, n) -> map(rs)).list();
    }

    public Approval get(UUID id) {
        expireDue();
        return jdbc.sql("SELECT " + COLS + " FROM mkt_ai_approval WHERE id = :id").param("id", id).query((rs, n) -> map(rs)).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "approval_not_found", "Approval not found"));
    }

    public Approval request(String actor, UUID campaignId, String rationale, String idempotencyKey) {
        flags.require(AiMarketingService.FLAG);
        if (idempotencyKey != null) {
            var existing = jdbc.sql("SELECT id FROM mkt_ai_approval WHERE requested_by = :a AND idempotency_key = :k")
                    .param("a", actor).param("k", idempotencyKey).query(UUID.class).optional();
            if (existing.isPresent()) return get(existing.get());
        }
        CampaignService.CampaignView c = campaigns.get(campaignId);
        boolean external = EXTERNAL_CHANNELS.contains(c.channel());
        AutonomyPolicy.Kind kind = external ? AutonomyPolicy.Kind.EXTERNAL_SPEND : AutonomyPolicy.Kind.INTERNAL_CHANGE;
        if (external) flags.require("marketing.ads_paid");
        long spend = external ? c.budgetTotalTenge() : 0;
        if (external && spend <= 0) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "budget_required", "A paid campaign needs a budget");
        check(kind, spend);
        UUID id = UUID.randomUUID();
        try {
            jdbc.sql("""
                    INSERT INTO mkt_ai_approval (id, action_type, kind, status, params, spend_tenge, rationale, idempotency_key, requested_by, expires_at)
                    VALUES (:id, 'launch_campaign', :k, 'PENDING_APPROVAL', CAST(:p AS jsonb), :sp, :r, :ik, :a, :exp)
                    """).param("id", id).param("k", kind.name()).param("p", mapper.writeValueAsString(java.util.Map.of("campaignId", campaignId.toString())))
                    .param("sp", spend).param("r", rationale).param("ik", idempotencyKey).param("a", actor)
                    .param("exp", OffsetDateTime.now().plus(TTL)).update();
        } catch (org.springframework.dao.DuplicateKeyException e) {
            return get(jdbc.sql("SELECT id FROM mkt_ai_approval WHERE requested_by = :a AND idempotency_key = :k")
                    .param("a", actor).param("k", idempotencyKey).query(UUID.class).single());
        }
        return get(id);
    }

    public Approval decide(String actor, UUID id, String decision, String note) {
        Approval a = get(id);
        if (!"PENDING_APPROVAL".equals(a.status()) && !("cancel".equals(decision) && "APPROVED".equals(a.status()))) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval is " + a.status());
        }
        String to;
        switch (decision) {
            case "approve" -> {
                if (fourEyes && actor.equals(a.requestedBy())) {
                    throw new ApiException(HttpStatus.FORBIDDEN, "four_eyes", "A request cannot be approved by its author");
                }
                check(AutonomyPolicy.Kind.valueOf(a.kind()), a.spendTenge());
                to = "APPROVED";
            }
            case "reject" -> to = "REJECTED";
            case "cancel" -> to = "CANCELLED";
            default -> throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_decision", "Unknown decision");
        }
        int n = jdbc.sql("UPDATE mkt_ai_approval SET status = :to, decided_by = :a, decided_at = current_timestamp, decision_note = :n "
                        + "WHERE id = :id AND status = :from")
                .param("to", to).param("a", actor).param("n", note).param("id", id).param("from", a.status()).update();
        if (n != 1) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval changed, reload it");
        return get(id);
    }

    /** Runs the approved action once. The claim is an atomic status change, so a double click or retry cannot execute twice. */
    public Approval execute(String actor, UUID id) {
        Approval a = get(id);
        if (!"APPROVED".equals(a.status())) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval is " + a.status());
        check(AutonomyPolicy.Kind.valueOf(a.kind()), a.spendTenge());
        int claimed = jdbc.sql("UPDATE mkt_ai_approval SET status = 'EXECUTING' WHERE id = :id AND status = 'APPROVED'").param("id", id).update();
        if (claimed != 1) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval is already being executed");
        try {
            campaigns.act(actor, a.campaignId(), "launch", "approval " + id);
            jdbc.sql("UPDATE mkt_ai_approval SET status = 'EXECUTED', executed_at = current_timestamp WHERE id = :id").param("id", id).update();
        } catch (RuntimeException e) {
            String code = e instanceof ApiException ae ? ae.code() : "execution_error";
            jdbc.sql("UPDATE mkt_ai_approval SET status = 'FAILED', failure_code = :c WHERE id = :id")
                    .param("c", code.length() > 60 ? code.substring(0, 60) : code).param("id", id).update();
        }
        return get(id);
    }

    private void expireDue() {
        jdbc.sql("UPDATE mkt_ai_approval SET status = 'EXPIRED' WHERE status IN ('PENDING_APPROVAL', 'APPROVED') AND expires_at < current_timestamp").update();
    }

    /** Policy check against owner settings and registered spend; called at request, approval and execution time. */
    private void check(AutonomyPolicy.Kind kind, long spend) {
        AiMarketingService.Settings s = ai.settings();
        long today = executedSpend(true);
        long total = executedSpend(false);
        AutonomyPolicy.Limits limits = new AutonomyPolicy.Limits(s.autonomyLevel(), s.emergencyStop(), s.externalOpsEnabled(), false,
                s.maxDailySpendTenge(), s.maxTotalSpendTenge(), 0, 0, Set.of(), null);
        AutonomyPolicy.Decision d = AutonomyPolicy.decide(limits, new AutonomyPolicy.Action("launch_campaign", kind, spend, 0, today, total), Instant.now());
        if (d.verdict() == AutonomyPolicy.Verdict.DENY) throw new ApiException(HttpStatus.CONFLICT, d.reason(), "Not permitted by the AI policy");
    }

    private long executedSpend(boolean todayOnly) {
        return jdbc.sql("SELECT coalesce(sum(spend_tenge), 0) FROM mkt_ai_approval WHERE status = 'EXECUTED' AND kind = 'EXTERNAL_SPEND'"
                + (todayOnly ? " AND executed_at >= date_trunc('day', current_timestamp)" : "")).query(Long.class).single();
    }
}
