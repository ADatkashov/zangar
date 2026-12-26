package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.core.env.Environment;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.ai.application.AiModels.PlanResult;
import com.zangar.homeservices.marketing.ai.application.AiModels.Settings;
import com.zangar.homeservices.marketing.ai.application.AiModels.Usage;
import com.zangar.homeservices.marketing.ai.domain.AiBudget;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.marketing.ai.domain.AutonomyPolicy;
import com.zangar.homeservices.marketing.ai.domain.InjectionGuard;
import com.zangar.homeservices.marketing.ai.infrastructure.AiAssistantRepository;
import com.zangar.homeservices.marketing.ai.infrastructure.MockAiProvider;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignInput;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;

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
    private static final Duration CALL_TIMEOUT = Duration.ofSeconds(20);

    private final AiAssistantRepository repository;
    private final AiSettingsService settings;
    private final MarketingFlags flags;
    private final CampaignService campaigns;
    private final ObjectMapper mapper;
    private final AiGateway gateway;
    private final ToolRegistry tools = ToolRegistry.stageOne();
    private final Map<String, AiBudget.Price> prices = Map.of("mock-1", new AiBudget.Price(0, 0));

    /** Only the offline mock exists, so the prod profile has no provider and refuses instead of producing mock drafts. */
    private final boolean providerAvailable;

    AiMarketingService(AiAssistantRepository repository, AiSettingsService settings, MarketingFlags flags, CampaignService campaigns,
                       ObjectMapper mapper, Environment env) {
        this.providerAvailable = !env.matchesProfiles("prod");
        this.repository = repository;
        this.settings = settings;
        this.flags = flags;
        this.campaigns = campaigns;
        this.mapper = mapper;
        // Only the offline mock provider exists until the owner supplies provider credentials (see docs/marketing/AI_PROVIDER_SETUP.md).
        this.gateway = new AiGateway(List.of(new MockAiProvider()), 12_000, 2, Duration.ofMillis(200), 5, Duration.ofSeconds(60),
                Clock.systemUTC(), d -> Thread.sleep(d.toMillis()));
    }

    public PlanResult plan(String actor, String brief) {
        flags.require(FLAG);
        if (!providerAvailable) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "ai_unavailable", "The AI assistant is temporarily unavailable");
        }
        Settings s = settings.settings();
        AutonomyPolicy.Limits limits = new AutonomyPolicy.Limits(s.autonomyLevel(), s.emergencyStop(), s.externalOpsEnabled(),
                s.autopilotEnabled(), s.maxDailySpendTenge(), s.maxTotalSpendTenge(), 0, 0, Set.of(), null);
        tools.authorize("create_campaign_draft", "control", Map.of("name", "draft", "objective", "acquisition", "channel", "organic"));
        AutonomyPolicy.Decision decision = AutonomyPolicy.decide(limits,
                new AutonomyPolicy.Action("create_campaign_draft", AutonomyPolicy.Kind.DRAFT, 0, 0, 0, 0), Instant.now());
        if (decision.verdict() != AutonomyPolicy.Verdict.EXECUTE) {
            throw new ApiException(HttpStatus.CONFLICT, "ai_not_permitted", "AI drafts are not permitted at the current autonomy level");
        }
        Usage u = settings.usage();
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
        CampaignView draft = campaigns.create(actor, new CampaignInput(title, objective, channel, null, null,
                null, mapper.createObjectNode().put("source", "ai_assistant").put("mock", r.mock()), null, null, null, 0L, 0L, null, null));
        insertRun(runId, prompt, r.provider(), r.model(), r.mock(), "SUCCEEDED", null, suspicious, redacted, draft.id(), actor);
        recordUsage(runId, r);
        return new PlanResult(runId, r.mock(), suspicious, json.path("rationale").asText(""), strings(json.path("assumptions")),
                strings(json.path("risks")), draft);
    }

    private void recordUsage(UUID runId, AiProvider.Result r) {
        long cost = AiBudget.costFor(prices, r.model(), r.inputTokens(), r.outputTokens());
        repository.insertUsage(runId, r.provider(), r.model(), r.inputTokens(), r.outputTokens(), cost);
    }

    private void insertRun(UUID id, PromptRegistry.Prompt p, String provider, String model, boolean mock, String status, String failure,
                           boolean injection, String brief, UUID campaignId, String actor) {
        repository.insertRun(id, p.id(), p.version(), provider, model, mock, status, failure, injection, brief, campaignId, actor);
    }

    private static List<String> strings(JsonNode n) {
        java.util.ArrayList<String> out = new java.util.ArrayList<>();
        if (n != null && n.isArray()) n.forEach(x -> out.add(x.asText("")));
        return out;
    }
}
