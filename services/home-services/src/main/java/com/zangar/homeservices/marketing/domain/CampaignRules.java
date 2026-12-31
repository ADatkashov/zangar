package com.zangar.homeservices.marketing.domain;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import tools.jackson.databind.JsonNode;

/** Content and timing rules of a campaign; transitions themselves are in {@link CampaignStateMachine}. */
public final class CampaignRules {
    private CampaignRules() {}

    public static void requireKnownStatus(String status) {
        if (status != null && !status.matches("DRAFT|SCHEDULED|ACTIVE|PAUSED|COMPLETED|ARCHIVED|CANCELLED|FAILED")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_status", "Unknown campaign status");
        }
    }

    public static void validateContent(OffsetDateTime startsAt, OffsetDateTime endsAt, Long budgetTotalTenge, Long budgetDailyTenge,
                                       String fundingSource, UUID partnerId) {
        if (startsAt != null && endsAt != null && !endsAt.isAfter(startsAt)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The campaign period is invalid");
        }
        long total = budgetTotalTenge == null ? 0 : budgetTotalTenge;
        long daily = budgetDailyTenge == null ? 0 : budgetDailyTenge;
        if (total < 0 || daily < 0 || (total > 0 && daily > total)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_budget", "The campaign budget is invalid");
        }
        if ("partner".equals(fundingSource) && partnerId == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_funding", "A partner-funded campaign needs a partner");
        }
    }

    /** Whom a campaign addresses: {@code audience.recipients}, CLIENT when absent; anything unknown is refused. */
    public static Audience recipients(JsonNode audience) {
        if (audience == null || !audience.hasNonNull("recipients")) return Audience.CLIENT;
        return Audience.of(audience.get("recipients").asText()).orElseThrow(
                () -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_campaign", "recipients must be CLIENT, PRO or BUSINESS"));
    }

    /** Target status of {@code action}, including the period preconditions of scheduling and launching. */
    public static String transition(String status, String approvalStatus, String startsAt, String endsAt, String action) {
        String to;
        try {
            to = CampaignStateMachine.next(status, action, approvalStatus);
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.NOT_FOUND, "unknown_action", "Unknown campaign action");
        } catch (IllegalStateException e) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", e.getMessage());
        }
        if ("schedule".equals(action) && (startsAt == null || endsAt == null)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "period_required", "Set the campaign period first");
        }
        if ("launch".equals(action) || "resume".equals(action)) {
            if (endsAt != null && !OffsetDateTime.parse(endsAt).isAfter(OffsetDateTime.now())) {
                throw new ApiException(HttpStatus.CONFLICT, "campaign_ended", "The campaign period has ended");
            }
        }
        return to;
    }
}
