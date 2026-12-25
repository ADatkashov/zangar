package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.domain.AiBudget;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.marketing.ai.domain.AutonomyPolicy;
import com.zangar.homeservices.marketing.ai.domain.InjectionGuard;
import com.zangar.homeservices.marketing.ai.infrastructure.MockAiProvider;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * AI marketing assistant, stage 1. The model only proposes; this service validates the proposal against allow-lists and writes an
 * editable campaign DRAFT (budget 0, never launched). AI is optional: when it is off or unavailable nothing else is affected.
 */
@Service
public class AiMarketingService {
    public static final String FLAG = "marketing.ai";
    private static final Set<String> OBJECTIVES = Set.of("acquisition", "activation", "retention", "winback", "awareness", "slot_fill");
    private static final Set<String> CHANNELS = Set.of("in_app_banner", "push", "sms", "email", "referral", "google_ads", "meta_ads",
            "tiktok_ads", "influencer", "offline_qr", "organic");
    /** Channels whose campaigns spend external money: an AI draft for them is allowed only as a draft, never launched here. */
    private static final Duration CALL_TIMEOUT = Duration.ofSeconds(20);

    public record Settings(int autonomyLevel, boolean emergencyStop, boolean externalOpsEnabled, boolean autopilotEnabled,
                           long monthlyLimitMicroUsd, long maxDailySpendTenge, long maxTotalSpendTenge, String updatedBy, String updatedAt) {}

    public record SettingsInput(int autonomyLevel, boolean emergencyStop, boolean externalOpsEnabled, boolean autopilotEnabled,
                                long monthlyLimitMicroUsd, long maxDailySpendTenge, long maxTotalSpendTenge) {}

    public record Usage(long monthMicroUsd, long monthLimitMicroUsd, long requestsThisMonth, long mockRequestsThisMonth) {}

    public record PlanResult(UUID runId, boolean mock, boolean injectionSuspected, String rationale, List<String> assumptions,
                             List<String> risks, CampaignService.CampaignView campaign) {}

    private final JdbcClient jdbc;
    private final MarketingFlags flags;
    private final CampaignService campaigns;
    private final ObjectMapper mapper;
    private final AiGateway gateway;
    private final ToolRegistry tools = ToolRegistry.stageOne();
    private final Map<String, AiBudget.Price> prices = Map.of("mock-1", new AiBudget.Price(0, 0));

    public AiMarketingService(JdbcClient jdbc, MarketingFlags flags, CampaignService campaigns, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.flags = flags;
        this.campaigns = campaigns;
        this.mapper = mapper;
        // Only the offline mock provider exists until the owner supplies provider credentials (see docs/marketing/AI_PROVIDER_SETUP.md).
        this.gateway = new AiGateway(List.of(new MockAiProvider()), 12_000, 2, Duration.ofMillis(200), 5, Duration.ofSeconds(60),
                Clock.systemUTC(), d -> Thread.sleep(d.toMillis()));
    }

    public Settings settings() {
        return jdbc.sql("""
                SELECT autonomy_level, emergency_stop, external_ops_enabled, autopilot_enabled, monthly_limit_micro_usd,
                       max_daily_spend_tenge, max_total_spend_tenge, updated_by, updated_at FROM mkt_ai_setting WHERE id = 1
                """).query((rs, n) -> new Settings(rs.getInt(1), rs.getBoolean(2), rs.getBoolean(3), rs.getBoolean(4), rs.getLong(5),
                rs.getLong(6), rs.getLong(7), rs.getString(8), rs.getObject(9, OffsetDateTime.class).toString())).single();
    }

    public Settings updateSettings(String actor, SettingsInput in) {
        if (in.autonomyLevel() < 0 || in.autonomyLevel() > 4) throw invalid("invalid_autonomy_level");
        if (in.monthlyLimitMicroUsd() < 0 || in.maxDailySpendTenge() < 0 || in.maxTotalSpendTenge() < 0) throw invalid("invalid_limit");
        if (in.maxDailySpendTenge() > in.maxTotalSpendTenge() && in.maxTotalSpendTenge() > 0) throw invalid("daily_exceeds_total");
        if (in.autonomyLevel() < 3 && (in.externalOpsEnabled() || in.autopilotEnabled())) throw invalid("external_ops_need_level_3");
        if (in.autonomyLevel() < 4 && in.autopilotEnabled()) throw invalid("autopilot_needs_level_4");
        jdbc.sql("""
                UPDATE mkt_ai_setting SET autonomy_level = :l, emergency_stop = :e, external_ops_enabled = :x, autopilot_enabled = :a,
                    monthly_limit_micro_usd = :m, max_daily_spend_tenge = :d, max_total_spend_tenge = :t, updated_by = :u,
                    updated_at = current_timestamp WHERE id = 1
                """).param("l", in.autonomyLevel()).param("e", in.emergencyStop()).param("x", in.externalOpsEnabled())
                .param("a", in.autopilotEnabled()).param("m", in.monthlyLimitMicroUsd()).param("d", in.maxDailySpendTenge())
                .param("t", in.maxTotalSpendTenge()).param("u", actor).update();
        return settings();
    }

    public Usage usage() {
        OffsetDateTime from = monthStart();
        long cost = jdbc.sql("SELECT coalesce(sum(cost_micro_usd), 0) FROM mkt_ai_usage WHERE created_at >= :f")
                .param("f", from).query(Long.class).single();
        long total = jdbc.sql("SELECT count(*) FROM mkt_ai_run WHERE created_at >= :f").param("f", from).query(Long.class).single();
        long mock = jdbc.sql("SELECT count(*) FROM mkt_ai_run WHERE created_at >= :f AND mock").param("f", from).query(Long.class).single();
        return new Usage(cost, settings().monthlyLimitMicroUsd(), total, mock);
    }

    public PlanResult plan(String actor, String brief) {
        flags.require(FLAG);
        Settings s = settings();
        AutonomyPolicy.Limits limits = new AutonomyPolicy.Limits(s.autonomyLevel(), s.emergencyStop(), s.externalOpsEnabled(),
                s.autopilotEnabled(), s.maxDailySpendTenge(), s.maxTotalSpendTenge(), 0, 0, Set.of(), null);
        tools.authorize("create_campaign_draft", "control", Map.of("name", "draft", "objective", "acquisition", "channel", "organic"));
        AutonomyPolicy.Decision decision = AutonomyPolicy.decide(limits,
                new AutonomyPolicy.Action("create_campaign_draft", AutonomyPolicy.Kind.DRAFT, 0, 0, 0, 0), Instant.now());
        if (decision.verdict() != AutonomyPolicy.Verdict.EXECUTE) {
            throw new ApiException(HttpStatus.CONFLICT, "ai_not_permitted", "AI drafts are not permitted at the current autonomy level");
        }
        Usage u = usage();
        if (!AiBudget.fits(Math.max(u.monthLimitMicroUsd(), 0), u.monthMicroUsd(), 0) && u.monthLimitMicroUsd() > 0) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "ai_budget_exhausted", "The monthly AI budget is used up");
        }
        String redacted = InjectionGuard.redact(brief);
        boolean suspicious = InjectionGuard.looksLikeInjection(brief);
        PromptRegistry.Prompt prompt = PromptRegistry.get("marketing_plan");
        String user = "<facts>\n" + InjectionGuard.wrapUntrusted("operator_brief", brief, 1500) + "\n</facts>";
        UUID runId = UUID.randomUUID();
        AiGateway.Outcome out;
        try {
            out = gateway.call(new AiProvider.Request("marketing_plan", prompt.id(), prompt.version(), "mock-1", prompt.system(), user, 800, CALL_TIMEOUT));
        } catch (AiGateway.AiUnavailableException e) {
            insertRun(runId, prompt, "none", "none", false, "FAILED", "provider_unavailable", suspicious, redacted, null, actor);
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "ai_unavailable", "The AI assistant is temporarily unavailable");
        }
        AiProvider.Result r = out.result();
        JsonNode json;
        String objective;
        String channel;
        try {
            json = mapper.readTree(r.text());
            objective = json.path("objective").asText("");
            channel = json.path("channel").asText("");
        } catch (RuntimeException e) {
            insertRun(runId, prompt, r.provider(), r.model(), r.mock(), "REJECTED", "invalid_output", suspicious, redacted, null, actor);
            recordUsage(runId, r);
            throw new ApiException(HttpStatus.BAD_GATEWAY, "ai_invalid_output", "The AI answer could not be used");
        }
        if (!OBJECTIVES.contains(objective) || !CHANNELS.contains(channel)) {
            insertRun(runId, prompt, r.provider(), r.model(), r.mock(), "REJECTED", "output_not_allowed", suspicious, redacted, null, actor);
            recordUsage(runId, r);
            throw new ApiException(HttpStatus.BAD_GATEWAY, "ai_invalid_output", "The AI answer could not be used");
        }
        String title = json.path("title").asText("AI draft");
        if (title.isBlank() || title.length() > 120) title = "AI draft";
        // Draft only: no budget, no schedule, platform-funded, inert until a human edits, submits and launches it.
        CampaignService.CampaignView draft = campaigns.create(actor, new CampaignService.CampaignInput(title, objective, channel, null, null,
                null, mapper.createObjectNode().put("source", "ai_assistant").put("mock", r.mock()), null, null, null, 0L, 0L, null, null));
        insertRun(runId, prompt, r.provider(), r.model(), r.mock(), "SUCCEEDED", null, suspicious, redacted, draft.id(), actor);
        recordUsage(runId, r);
        return new PlanResult(runId, r.mock(), suspicious, json.path("rationale").asText(""), strings(json.path("assumptions")),
                strings(json.path("risks")), draft);
    }

    private void recordUsage(UUID runId, AiProvider.Result r) {
        long cost = AiBudget.costFor(prices, r.model(), r.inputTokens(), r.outputTokens());
        jdbc.sql("INSERT INTO mkt_ai_usage (run_id, provider, model, input_tokens, output_tokens, cost_micro_usd) VALUES (:r, :p, :m, :i, :o, :c)")
                .param("r", runId).param("p", r.provider()).param("m", r.model()).param("i", r.inputTokens())
                .param("o", r.outputTokens()).param("c", cost).update();
    }

    private void insertRun(UUID id, PromptRegistry.Prompt p, String provider, String model, boolean mock, String status, String failure,
                           boolean injection, String brief, UUID campaignId, String actor) {
        jdbc.sql("""
                INSERT INTO mkt_ai_run (id, purpose, prompt_id, prompt_version, provider, model, mock, status, failure_code, injection_flag,
                    brief_redacted, campaign_id, requested_by)
                VALUES (:id, 'marketing_plan', :pi, :pv, :pr, :m, :mock, :s, :f, :inj, :b, :c, :a)
                """).param("id", id).param("pi", p.id()).param("pv", p.version()).param("pr", provider).param("m", model)
                .param("mock", mock).param("s", status).param("f", failure).param("inj", injection)
                .param("b", brief.length() > 2000 ? brief.substring(0, 2000) : brief).param("c", campaignId).param("a", actor).update();
    }

    private static List<String> strings(JsonNode n) {
        java.util.ArrayList<String> out = new java.util.ArrayList<>();
        if (n != null && n.isArray()) n.forEach(x -> out.add(x.asText("")));
        return out;
    }

    private static OffsetDateTime monthStart() {
        return OffsetDateTime.now(ZoneOffset.UTC).withDayOfMonth(1).toLocalDate().atStartOfDay().atOffset(ZoneOffset.UTC);
    }

    private static ApiException invalid(String code) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, "Invalid AI settings");
    }
}
