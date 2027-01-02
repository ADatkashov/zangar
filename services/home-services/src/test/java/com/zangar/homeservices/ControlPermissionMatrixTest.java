package com.zangar.homeservices;

import com.zangar.homeservices.operators.domain.OperatorPermission;
import com.zangar.homeservices.operators.domain.OperatorRole;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpMethod;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.request;

/**
 * ADR-016: the operator permission of every Control operation, declared here independently of the annotations. A new Control
 * endpoint fails this test until it is added to the matrix; every row is then called by each operator role. Uses its own
 * database, because the allowed calls really run.
 */
@SpringBootTest
@AutoConfigureMockMvc
class ControlPermissionMatrixTest extends IntegrationBase {
    private static final String PREFIX = "/api/v1/control";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("control_matrix");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired @Qualifier("requestMappingHandlerMapping") RequestMappingHandlerMapping mapping;

    /** Permission (any one of those joined by +) to the operations that need it. */
    private static final String[][] MATRIX = {
            {"ORDERS_READ", """
                    GET /performance
                    GET /dashboard
                    GET /order-history
                    GET /booking-requests
                    GET /booking-requests/{id}/events
                    GET /events
                    GET /settings/orders
                    GET /services/{id}
                    GET /services/{id}/attributes
                    GET /categories
                    GET /services
                    GET /dispute-cases
                    GET /dispute-cases/export
                    GET /dispute-cases/{id}
                    GET /disputes
                    GET /disputes/{id}/messages
                    GET /disputes/{id}/photos/{photoId}/view
                    GET /cities
                    GET /geo/districts
                    GET /geo/zones
                    GET /geo/zones/{id}
                    GET /geo/coverage
                    GET /home/sections
                    GET /home/collections
                    GET /home/offers
                    GET /booking-requests/{id}/estimates
                    GET /booking-requests/{id}/photos
                    GET /booking-requests/{id}/photos/{photoId}/view
                    GET /notifications
                    POST /notifications/read
                    POST /notifications/{id}/read
                    GET /booking-requests/{id}/communications
                    GET /orders
                    GET /orders/{id}/details
                    GET /partners
                    GET /realtime/events
                    GET /reviews/summary
                    GET /reviews
                    GET /reviews/{id}
                    GET /reviews/{id}/photos/{photoId}/view
                    GET /review-complaints
                    GET /reviews/{id}/replies
                    GET /reviews/analytics
                    GET /settings/notifications
                    GET /settings/integrations
                    GET /settings/maintenance
                    POST /settings/maintenance/integrity-check
                    GET /specialist-requests
                    GET /specialist-services
                    GET /partners/{id}/specialists
                    GET /specialists
                    GET /specialists/{id}/schedule
                    GET /specialists/{id}/profile
                    GET /system/status
                    GET /orders/{id}/master-location
                    GET /verticals
                    """},
            {"CATALOG_WRITE", """
                    POST /services
                    PUT /services/{id}
                    PUT /services/{id}/attributes
                    POST /categories/{id}/image
                    POST /categories/{id}/image/confirm
                    PUT /services/{id}/featured
                    PUT /specialists/{id}/verification
                    PUT /specialists/{id}/restriction
                    POST /categories
                    PUT /categories/{id}
                    POST /services/{id}/activate
                    POST /services/{id}/deactivate
                    POST /services/{id}/moderation
                    POST /cities
                    PUT /cities/{slug}
                    POST /geo/districts
                    PUT /geo/districts/{id}
                    POST /geo/zones
                    PUT /geo/zones/{id}
                    PUT /home/sections
                    DELETE /home/sections
                    POST /home/collections
                    PUT /home/collections/{id}
                    POST /home/offers
                    PUT /home/offers/{id}
                    PUT /specialists/{id}/services/{offerId}
                    PUT /specialists/{id}/profile
                    PUT /specialists/{id}/active
                    PUT /verticals/{code}
                    """},
            {"MARKETING_READ", """
                    GET /banners
                    GET /marketing/budgets
                    GET /marketing/budgets/journal
                    GET /marketing/spend
                    GET /marketing/campaigns/{id}/spend-gate
                    GET /marketing/calendar
                    GET /marketing/audiences
                    GET /marketing/emergency-stop
                    GET /marketing/providers
                    GET /marketing/integrations
                    GET /marketing/deep-links
                    GET /marketing/content/export
                    GET /marketing/content/{id}/check
                    GET /marketing/providers/{key}/cost
                    GET /marketing/ai/approvals
                    GET /marketing/ai/approvals/{id}
                    GET /marketing/ai/settings
                    GET /marketing/ai/agents
                    GET /marketing/ai/agent-tasks/{id}
                    GET /marketing/ai/agent-tasks
                    GET /marketing/content
                    GET /marketing/content/{id}
                    GET /marketing/content/{id}/versions
                    GET /marketing/content/{id}/history
                    GET /marketing/ai/usage
                    GET /marketing/attribution/summary
                    GET /marketing/campaigns
                    GET /marketing/campaigns/{id}
                    GET /marketing/campaigns/{id}/history
                    GET /marketing/experiments
                    GET /marketing/experiments/{id}/results
                    GET /marketing/dashboard
                    GET /marketing/promos/page
                    GET /marketing/campaigns/page
                    GET /marketing/mailings
                    GET /marketing/overview
                    GET /marketing/flags
                    GET /marketing/events/catalog
                    GET /marketing/analytics/funnels
                    GET /marketing/analytics/retention
                    GET /marketing/analytics/summary
                    GET /marketing/analytics/revenue
                    GET /marketing/analytics/supply-demand
                    GET /marketing/promos
                    GET /marketing/promos/{id}
                    GET /marketing/promos/{id}/redemptions
                    GET /marketing/campaigns/{id}/push/report
                    GET /marketing/referral/program
                    GET /marketing/referrals
                    GET /marketing/consent/stats
                    GET /marketing/segments
                    GET /marketing/segments/{id}/estimate
                    GET /marketing/market/competitors
                    GET /marketing/market/observations
                    GET /marketing/market/report
                    GET /marketing/automations/triggers
                    GET /marketing/automations
                    GET /marketing/automations/{id}
                    GET /marketing/automations/{id}/runs
                    GET /marketing/automations/dead-letters
                    GET /marketing/automations/tasks
                    """},
            {"MARKETING_WRITE", """
                    POST /marketing/deep-links
                    POST /marketing/deep-links/{code}/deactivate
                    POST /banners
                    PUT /banners/{id}
                    POST /banners/{id}/image
                    POST /banners/{id}/image/confirm
                    POST /marketing/ai/approvals
                    POST /marketing/ai/approvals/{id}/execute
                    POST /marketing/ai/plan
                    POST /marketing/ai/agents/{agent}/tasks
                    POST /marketing/ai/agent-tasks/{id}/content
                    POST /marketing/content
                    PUT /marketing/content/{id}
                    POST /marketing/content/{id}/submit
                    POST /marketing/content/{id}/schedule
                    POST /marketing/content/{id}/unschedule
                    POST /marketing/content/{id}/archive
                    POST /marketing/campaigns
                    PUT /marketing/campaigns/{id}
                    POST /marketing/campaigns/{id}/submit
                    POST /marketing/campaigns/{id}/duplicate
                    POST /marketing/campaigns/{id}/actions/{action}
                    POST /marketing/experiments
                    POST /marketing/experiments/{id}/start
                    POST /marketing/experiments/{id}/stop
                    POST /marketing/promos
                    PUT /marketing/promos/{id}
                    POST /marketing/promos/{id}/activate
                    POST /marketing/promos/{id}/deactivate
                    POST /marketing/campaigns/{id}/push/dispatch
                    PUT /marketing/referral/program
                    POST /marketing/referrals/qualify
                    POST /marketing/referrals/{id}/revoke
                    POST /marketing/segments
                    POST /marketing/segments/preview
                    POST /marketing/segments/{id}/deactivate
                    POST /marketing/market/competitors
                    PUT /marketing/market/competitors/{id}
                    POST /marketing/market/observations
                    PUT /marketing/market/observations/{id}
                    POST /marketing/market/observations/{id}/archive
                    POST /marketing/automations
                    PUT /marketing/automations/{id}/draft
                    POST /marketing/automations/{id}/disable
                    POST /marketing/automations/stop-all
                    POST /marketing/automations/preview
                    POST /marketing/automations/{id}/dry-run
                    POST /marketing/automations/{id}/run
                    POST /marketing/automations/dead-letters/{jobId}/requeue
                    POST /marketing/automations/tasks/{taskId}/close
                    POST /marketing/providers/{key}/dry-run
                    """},
            {"MARKETING_APPROVE", """
                    POST /marketing/ai/approvals/{id}/decision
                    POST /marketing/ai/agent-tasks/{id}/approve
                    POST /marketing/ai/agent-tasks/{id}/reject
                    POST /marketing/content/{id}/approve
                    POST /marketing/content/{id}/reject
                    POST /marketing/campaigns/{id}/approve
                    POST /marketing/campaigns/{id}/reject
                    POST /marketing/automations/{id}/publish
                    POST /marketing/automations/{id}/enable
                    POST /marketing/automations/resume-all
                    """},
            {"MARKETING_BUDGET", """
                    PUT /marketing/budgets
                    POST /marketing/spend
                    POST /marketing/emergency-stop/engage
                    """},
            {"MARKETING_SPEND_CONFIRM", """
                    POST /marketing/campaigns/{id}/spend-confirmation
                    POST /marketing/providers/{key}/campaigns
                    POST /marketing/emergency-stop/release
                    """},
            {"PARTNER_LEADS", """
                    GET /marketing/partner-leads
                    POST /marketing/partner-leads
                    GET /marketing/partner-leads/funnel
                    GET /marketing/partner-leads/retention
                    GET /marketing/partner-leads/{id}
                    PUT /marketing/partner-leads/{id}
                    POST /marketing/partner-leads/{id}/stage
                    POST /marketing/partner-leads/{id}/contacts
                    PUT /marketing/partner-leads/{id}/links
                    POST /marketing/partner-leads/{id}/erase
                    """},
            {"DISPUTES_RESOLVE", """
                    POST /dispute-cases/{id}/decision
                    POST /disputes/{id}/resolve
                    POST /disputes/{id}/messages
                    POST /booking-requests/{id}/cancel
                    POST /booking-requests/{id}/reschedule
                    POST /booking-requests/{id}/notes
                    PUT /reviews/{id}/publication
                    POST /review-complaints/{id}/decision
                    POST /reviews/{id}/replies
                    GET /support/queue
                    GET /support/sla
                    PUT /support-requests/{id}/assignment
                    PUT /support-requests/{id}/priority
                    GET /support-requests/{id}/notes
                    POST /support-requests/{id}/notes
                    GET /support-requests
                    POST /support-requests/{id}/reply
                    GET /support-requests/{id}/messages
                    POST /support-requests/{id}/messages
                    GET /support-requests/{id}/photos/{photoId}/view
                    """},
            {"FINANCE_READ", """
                    GET /payments/totals
                    GET /payments/report
                    GET /payments/rules
                    GET /finance/payments
                    GET /finance/payments/{id}
                    GET /finance/payment-returns
                    GET /finance/payment-mode
                    GET /finance/reconciliation
                    GET /finance/refunds
                    GET /finance/payouts
                    GET /finance/payouts/{partnerId}
                    GET /finance/export
                    GET /payments
                    GET /payments/payouts
                    GET /payments/payouts/{partnerId}/legs
                    GET /payments/{intentId}/settlement
                    """},
            {"FINANCE_WRITE", """
                    POST /payments/rules
                    POST /finance/payments/{id}/refund
                    POST /finance/payment-returns/{returnId}/confirm
                    POST /finance/payment-returns/{returnId}/cancel
                    POST /payments/{intentId}/refund
                    """},
            {"CLIENTS_READ", """
                    GET /clients/page
                    GET /clients
                    GET /clients/export
                    GET /clients/blocked
                    GET /clients/{subject}
                    GET /clients/{subject}/orders
                    GET /clients/{subject}/feedback
                    """},
            {"CLIENTS_ADDRESSES_READ", """
                    GET /clients/{subject}/addresses
                    """},
            {"CLIENTS_BLOCK", """
                    POST /clients/{subject}/block
                    POST /clients/{subject}/unblock
                    """},
            {"CLIENTS_BLOCK+CATALOG_WRITE", """
                    GET /restrictions
                    POST /restrictions/{id}/appeal-decision
                    """},
            {"PARTNERS_MANAGE", """
                    GET /business-applications
                    GET /business-applications/{id}
                    GET /business-applications/{id}/history
                    GET /business-applications/{id}/logo
                    POST /business-applications/{id}/decision
                    POST /partners
                    POST /specialist-requests/{id}/decision
                    POST /partners/{id}/specialists
                    PUT /partners/{id}/specialists/{specialistId}/account
                    """},
            {"ADMINS_MANAGE", """
                    PUT /settings/orders
                    PUT /marketing/ai/settings
                    PUT /marketing/flags/{key}
                    GET /admins
                    GET /admins/export
                    POST /admins
                    PUT /admins/{subject}/role
                    POST /admins/{subject}/deactivate
                    POST /admins/{subject}/activate
                    PUT /settings/maintenance/mode
                    PUT /settings/maintenance/window
                    DELETE /settings/maintenance/window
                    """},
            {"AUDIT_READ", """
                    GET /audit-log
                    GET /configuration-log
                    GET /monitoring
                    GET /partners/{id}/member-audit
                    """},
            {"ANALYTICS_READ", """
                    GET /analytics/retention
                    GET /analytics/overview
                    GET /analytics/reports/preview
                    GET /analytics/reports/export
                    GET /analytics/reports/templates
                    POST /analytics/reports/templates
                    DELETE /analytics/reports/templates/{id}
                    """},
            {"CHAT_REVIEW", """
                    GET /orders/{id}/chat
                    """},
            {"SECURITY_READ", """
                    GET /security/summary
                    GET /security/roles
                    GET /security/deletion-requests
                    GET /security/events
                    GET /security/incidents
                    GET /security/incidents/{id}
                    GET /security/fraud-cases
                    GET /security/fraud-cases/{id}
                    GET /security/rules
                    GET /security/rules/{key}/history
                    GET /security/policies
                    GET /security/policies/{key}
                    """},
            {"SECURITY_MANAGE", """
                    POST /security/incidents
                    PUT /security/incidents/{id}/assignment
                    PUT /security/incidents/{id}/severity
                    POST /security/incidents/{id}/status
                    POST /security/fraud-cases/{id}/decision
                    PUT /security/rules/{key}
                    POST /security/policies/{key}/versions
                    POST /security/policies/{key}/versions/{version}/decision
                    """},
            {"VERIFICATION_READ", """
                    GET /verifications
                    GET /verifications/{id}
                    """},
            {"VERIFICATION_MANAGE", """
                    GET /verifications/{id}/documents/{documentId}/view
                    POST /verifications/{id}/decision
                    """},
            {"FINANCE_READ+ANALYTICS_READ", """
                    GET /dashboard/insights
                    """},
    };

    private static final String ID = "00000000-0000-4000-8000-000000000001";
    /** Query strings of operations with required parameters: binding runs before method security. */
    private static final Map<String, String> QUERIES = Map.of(
            "GET /marketing/attribution/summary", "?from=2026-01-01T00:00:00Z&to=2026-02-01T00:00:00Z",
            "GET /payments/report", "?from=2026-01-01&to=2026-02-01",
            "GET /analytics/overview", "?from=2026-01-01T00:00:00Z&to=2026-02-01T00:00:00Z",
            "GET /analytics/reports/preview", "?type=orders&from=2026-01-01T00:00:00Z&to=2026-02-01T00:00:00Z",
            "GET /analytics/reports/export", "?type=orders&from=2026-01-01T00:00:00Z&to=2026-02-01T00:00:00Z",
            "GET /geo/coverage", "?city=almaty",
            "DELETE /home/sections", "?city=almaty",
            "GET /finance/export", "?kind=payments",
            "GET /marketing/calendar", "?from=2026-01-01T00:00:00Z&to=2026-02-01T00:00:00Z",
            "GET /marketing/market/report", "?from=2026-01-01&to=2026-02-01");
    /** Bodies that pass bean validation, for the same reason. */
    private static final Map<String, String> BODIES = bodies();

    private static Map<String, String> bodies() {
        Map<String, String> b = new LinkedHashMap<>();
        b.put("POST /analytics/reports/templates", "{\"name\":\"m\",\"type\":\"orders\",\"params\":{}}");
        b.put("PUT /settings/orders", "{\"decisionWindowMinutes\":60,\"minLeadMinutes\":0,\"version\":999999}");
        b.put("POST /banners", "{\"titleRu\":\"a\",\"titleKk\":\"a\",\"titleEn\":\"a\",\"ctaRu\":\"a\",\"ctaKk\":\"a\",\"ctaEn\":\"a\",\"actionType\":\"catalog\"}");
        b.put("PUT /banners/{id}", "{\"titleRu\":\"a\",\"titleKk\":\"a\",\"titleEn\":\"a\",\"ctaRu\":\"a\",\"ctaKk\":\"a\",\"ctaEn\":\"a\",\"actionType\":\"catalog\"}");
        b.put("POST /services", "{\"partnerId\":\"00000000-0000-4000-8000-000000000001\",\"city\":\"almaty\",\"title\":\"t\",\"summary\":\"s\",\"categoryId\":\"00000000-0000-4000-8000-000000000001\",\"priceFrom\":1,\"priceType\":\"from\",\"durationMinutes\":60}");
        b.put("PUT /services/{id}", "{\"partnerId\":\"00000000-0000-4000-8000-000000000001\",\"city\":\"almaty\",\"title\":\"t\",\"summary\":\"s\",\"categoryId\":\"00000000-0000-4000-8000-000000000001\",\"priceFrom\":1,\"priceType\":\"from\",\"durationMinutes\":60}");
        b.put("PUT /services/{id}/attributes", "{\"items\":[]}");
        b.put("POST /banners/{id}/image", "{\"contentType\":\"image/png\",\"sizeBytes\":10,\"revision\":\"abcdef012345\"}");
        b.put("POST /banners/{id}/image/confirm", "{\"contentType\":\"image/png\",\"sizeBytes\":10,\"revision\":\"abcdef012345\"}");
        b.put("POST /categories/{id}/image", "{\"contentType\":\"image/png\",\"sizeBytes\":10,\"revision\":\"abcdef012345\"}");
        b.put("POST /categories/{id}/image/confirm", "{\"contentType\":\"image/png\",\"sizeBytes\":10,\"revision\":\"abcdef012345\"}");
        b.put("PUT /services/{id}/featured", "{\"featured\":true}");
        b.put("PUT /specialists/{id}/verification", "{\"verified\":true}");
        b.put("PUT /specialists/{id}/restriction", "{\"restricted\":true,\"reason\":\"matrix check\"}");
        b.put("POST /categories", "{\"titleRu\":\"a\",\"titleKk\":\"a\",\"titleEn\":\"a\"}");
        b.put("PUT /categories/{id}", "{\"titleRu\":\"a\",\"titleKk\":\"a\",\"titleEn\":\"a\"}");
        b.put("POST /services/{id}/moderation", "{\"decision\":\"approve\"}");
        b.put("POST /restrictions/{id}/appeal-decision", "{\"decision\":\"reject\",\"reason\":\"matrix check\"}");
        b.put("POST /clients/{subject}/block", "{\"reasonCode\":\"other\",\"reason\":\"matrix check\"}");
        b.put("POST /clients/{subject}/unblock", "{\"reason\":\"matrix check\"}");
        b.put("POST /dispute-cases/{id}/decision", "{\"outcome\":\"resolved\",\"resolution\":\"matrix check\"}");
        b.put("POST /disputes/{id}/resolve", "{\"outcome\":\"resolved\",\"resolution\":\"matrix check\"}");
        b.put("POST /disputes/{id}/messages", "{\"id\":\"00000000-0000-4000-8000-000000000001\",\"body\":\"matrix\"}");
        // A box with one side: an allowed operator gets 422 and no city is created.
        b.put("POST /cities", "{\"slug\":\"matrix-city\",\"nameRu\":\"a\",\"nameKk\":\"a\",\"nameEn\":\"a\",\"north\":1}");
        b.put("PUT /cities/{slug}", "{\"nameRu\":\"a\",\"nameKk\":\"a\",\"nameEn\":\"a\"}");
        b.put("POST /geo/districts", "{\"city\":\"nowhere\",\"nameRu\":\"a\",\"nameKk\":\"a\",\"nameEn\":\"a\"}");
        b.put("PUT /geo/districts/{id}", "{\"city\":\"nowhere\",\"nameRu\":\"a\",\"nameKk\":\"a\",\"nameEn\":\"a\"}");
        b.put("POST /geo/zones", "{\"city\":\"nowhere\",\"name\":\"a\",\"polygon\":[{\"lat\":1,\"lon\":1},{\"lat\":1,\"lon\":2},{\"lat\":2,\"lon\":2}]}");
        b.put("PUT /geo/zones/{id}", "{\"city\":\"nowhere\",\"name\":\"a\",\"polygon\":[{\"lat\":1,\"lon\":1},{\"lat\":1,\"lon\":2},{\"lat\":2,\"lon\":2}]}");
        b.put("PUT /home/sections", "{\"sections\":[{\"key\":\"categories\",\"enabled\":true,\"limit\":8}]}");
        b.put("POST /home/collections", "{\"section\":\"seasonal\",\"serviceIds\":[]}");
        b.put("PUT /home/collections/{id}", "{\"section\":\"seasonal\",\"serviceIds\":[]}");
        b.put("POST /home/offers", "{\"serviceId\":\"00000000-0000-4000-8000-000000000001\",\"percent\":10,\"startsAt\":\"2026-01-01T00:00:00Z\",\"endsAt\":\"2026-02-01T00:00:00Z\",\"partnerAgreement\":\"ok\"}");
        b.put("PUT /home/offers/{id}", "{\"serviceId\":\"00000000-0000-4000-8000-000000000001\",\"percent\":10,\"startsAt\":\"2026-01-01T00:00:00Z\",\"endsAt\":\"2026-02-01T00:00:00Z\",\"partnerAgreement\":\"ok\"}");
        b.put("POST /marketing/ai/approvals", "{\"campaignId\":\"00000000-0000-4000-8000-000000000001\"}");
        b.put("POST /marketing/ai/approvals/{id}/decision", "{\"decision\":\"approve\"}");
        b.put("PUT /marketing/ai/settings", "{\"autonomyLevel\":0,\"emergencyStop\":false,\"externalOpsEnabled\":false,\"autopilotEnabled\":false,\"monthlyLimitMicroUsd\":0,\"maxDailySpendTenge\":0,\"maxTotalSpendTenge\":0}");
        b.put("POST /marketing/ai/plan", "{\"brief\":\"matrix\"}");
        b.put("POST /marketing/ai/agents/{agent}/tasks", "{\"action\":\"research_brief\",\"brief\":\"matrix\"}");
        b.put("POST /marketing/content", "{\"type\":\"social_post\",\"expectedVersion\":1,\"name\":\"matrix\",\"variants\":{\"ru\":{\"title\":\"t\",\"body\":\"b\"}}}");
        b.put("PUT /marketing/content/{id}", "{\"type\":\"social_post\",\"expectedVersion\":1,\"name\":\"matrix\",\"variants\":{\"ru\":{\"title\":\"t\",\"body\":\"b\"}}}");
        b.put("POST /marketing/content/{id}/submit", "{\"version\":1}");
        b.put("POST /marketing/content/{id}/approve", "{\"version\":1}");
        b.put("POST /marketing/content/{id}/reject", "{\"version\":1}");
        b.put("POST /marketing/content/{id}/schedule", "{\"version\":1,\"date\":\"2027-06-01\"}");
        b.put("POST /marketing/ai/agent-tasks/{id}/approve", "{}");
        b.put("POST /marketing/ai/agent-tasks/{id}/reject", "{}");
        b.put("POST /marketing/ai/agent-tasks/{id}/content", "{\"type\":\"social_post\",\"locale\":\"ru\",\"name\":\"matrix\",\"title\":\"t\"}");
        b.put("POST /marketing/campaigns", "{\"name\":\"matrix\",\"objective\":\"acquisition\",\"channel\":\"organic\"}");
        b.put("PUT /marketing/campaigns/{id}", "{\"name\":\"matrix\",\"objective\":\"acquisition\",\"channel\":\"organic\"}");
        b.put("POST /marketing/campaigns/{id}/approve", "{}");
        b.put("POST /marketing/campaigns/{id}/reject", "{}");
        b.put("POST /marketing/campaigns/{id}/actions/{action}", "{}");
        b.put("POST /marketing/providers/{key}/dry-run", "{}");
        b.put("POST /marketing/deep-links", "{\"code\":\"matrix-link\",\"target\":\"home\",\"vertical\":\"nowhere\",\"utmSource\":\"m\",\"utmMedium\":\"m\"}");
        b.put("POST /marketing/providers/{key}/campaigns", "{\"campaignId\":\"00000000-0000-4000-8000-000000000001\"}");
        b.put("PUT /marketing/budgets", "{\"scope\":\"global\",\"month\":\"2027-06\",\"amountTenge\":0}");
        b.put("POST /marketing/spend", "{\"amountTenge\":1,\"sourceNote\":\"matrix\",\"idempotencyKey\":\"matrix-key-1\"}");
        b.put("POST /marketing/campaigns/{id}/spend-confirmation", "{\"amountTenge\":1}");
        b.put("POST /marketing/emergency-stop/engage", "{\"reason\":\"matrix check\"}");
        b.put("POST /marketing/emergency-stop/release", "{\"reason\":\"matrix check\"}");
        b.put("POST /marketing/experiments", "{\"key\":\"matrix\",\"name\":\"m\",\"variants\":[]}");
        b.put("PUT /marketing/flags/{key}", "{\"enabled\":false}");
        b.put("POST /marketing/promos", "{\"code\":\"MATRIX1\",\"kind\":\"fixed\",\"value\":1,\"startsAt\":\"2026-01-01T00:00:00Z\",\"endsAt\":\"2026-02-01T00:00:00Z\"}");
        b.put("PUT /marketing/promos/{id}", "{\"kind\":\"fixed\",\"value\":1,\"startsAt\":\"2026-01-01T00:00:00Z\",\"endsAt\":\"2026-02-01T00:00:00Z\"}");
        b.put("PUT /marketing/referral/program", "{\"referrerRewardTenge\":0,\"refereeRewardTenge\":0,\"minOrderTenge\":0,\"maxRewardedPerReferrer\":1,\"rewardValidDays\":1}");
        b.put("POST /marketing/referrals/qualify", "{\"orderId\":\"00000000-0000-4000-8000-000000000001\"}");
        b.put("POST /marketing/referrals/{id}/revoke", "{\"reason\":\"matrix check\"}");
        b.put("POST /marketing/segments", "{\"name\":\"matrix\",\"rule\":{}}");
        b.put("POST /marketing/segments/preview", "{\"rule\":{}}");
        b.put("POST /marketing/partner-leads", "{\"type\":\"company\",\"direction\":\"beauty\",\"city\":\"nowhere\",\"source\":\"other\",\"contactName\":\"M\",\"consentNote\":\"matrix\"}");
        b.put("PUT /marketing/partner-leads/{id}", "{\"type\":\"company\",\"direction\":\"beauty\",\"city\":\"nowhere\",\"source\":\"other\",\"contactName\":\"M\",\"consentNote\":\"matrix\"}");
        b.put("POST /marketing/partner-leads/{id}/stage", "{\"stage\":\"CONTACTED\"}");
        b.put("POST /marketing/partner-leads/{id}/contacts", "{\"channel\":\"phone\",\"outcome\":\"reached\"}");
        b.put("PUT /marketing/partner-leads/{id}/links", "{}");
        b.put("POST /marketing/market/competitors", "{\"name\":\"matrix\"}");
        b.put("PUT /marketing/market/competitors/{id}", "{\"name\":\"matrix\"}");
        b.put("POST /marketing/market/observations", "{\"category\":\"market_fact\",\"kind\":\"confirmed_fact\",\"title\":\"t\",\"body\":\"b\"}");
        b.put("PUT /marketing/market/observations/{id}", "{\"category\":\"market_fact\",\"kind\":\"confirmed_fact\",\"title\":\"t\",\"body\":\"b\"}");
        b.put("POST /marketing/automations", "{\"name\":\"matrix\",\"definition\":{}}");
        b.put("PUT /marketing/automations/{id}/draft", "{\"definition\":{}}");
        b.put("POST /marketing/automations/preview", "{\"definition\":{}}");
        b.put("POST /marketing/automations/tasks/{taskId}/close", "{\"status\":\"done\"}");
        b.put("POST /business-applications/{id}/decision", "{\"action\":\"START\",\"submissionId\":\"00000000-0000-4000-8000-000000000001\"}");
        b.put("POST /verifications/{id}/decision", "{\"action\":\"START\",\"version\":1}");
        b.put("POST /admins", "{\"subject\":\"matrix-invitee\",\"displayName\":\"M\",\"role\":\"analyst\"}");
        b.put("PUT /admins/{subject}/role", "{\"role\":\"analyst\"}");
        b.put("POST /admins/{subject}/deactivate", "{\"reason\":\"matrix check\"}");
        b.put("POST /admins/{subject}/activate", "{\"reason\":\"matrix check\"}");
        b.put("POST /booking-requests/{id}/cancel", "{\"category\":\"other\",\"reason\":\"matrix check\"}");
        b.put("POST /booking-requests/{id}/reschedule", "{\"slot\":\"2027-06-01T05:00:00Z\",\"reason\":\"matrix check\"}");
        b.put("POST /booking-requests/{id}/notes", "{\"body\":\"matrix\"}");
        b.put("POST /partners", "{\"name\":\"Matrix partner\",\"memberSubject\":\"matrix-member\"}");
        b.put("POST /payments/rules", "{\"requestId\":\"00000000-0000-4000-8000-000000000001\",\"tier\":\"global\",\"startsAt\":\"2026-01-01T00:00:00Z\",\"enabled\":false,\"bps\":0,\"reason\":\"matrix check\"}");
        b.put("POST /finance/payments/{id}/refund", "{\"reason\":\"matrix check\"}");
        b.put("POST /finance/payment-returns/{returnId}/confirm", "{\"reason\":\"matrix check\"}");
        b.put("POST /finance/payment-returns/{returnId}/cancel", "{\"reason\":\"matrix check\"}");
        b.put("POST /payments/{intentId}/refund", "{}");
        b.put("PUT /reviews/{id}/publication", "{\"published\":true}");
        b.put("POST /review-complaints/{id}/decision", "{\"decision\":\"in_work\"}");
        b.put("POST /reviews/{id}/replies", "{\"body\":\"matrix\"}");
        b.put("PUT /settings/maintenance/mode", "{\"enabled\":false}");
        b.put("PUT /settings/maintenance/window", "{\"startsAt\":\"2027-06-01T05:00:00Z\",\"endsAt\":\"2027-06-01T06:00:00Z\",\"reason\":\"matrix check\"}");
        b.put("POST /specialist-requests/{id}/decision", "{\"decision\":\"in_review\"}");
        b.put("PUT /specialists/{id}/services/{offerId}", "{\"active\":true}");
        b.put("POST /partners/{id}/specialists", "{\"name\":\"Matrix\"}");
        b.put("PUT /partners/{id}/specialists/{specialistId}/account", "{\"memberSubject\":\"matrix-specialist\"}");
        b.put("PUT /specialists/{id}/profile", "{\"name\":\"Matrix\"}");
        b.put("PUT /specialists/{id}/active", "{\"active\":true}");
        b.put("PUT /support-requests/{id}/assignment", "{}");
        b.put("PUT /support-requests/{id}/priority", "{\"priority\":\"low\"}");
        b.put("POST /support-requests/{id}/notes", "{\"body\":\"matrix\"}");
        b.put("POST /support-requests/{id}/reply", "{\"reply\":\"matrix\"}");
        b.put("POST /support-requests/{id}/messages", "{\"id\":\"00000000-0000-4000-8000-000000000001\",\"body\":\"matrix\"}");
        b.put("PUT /verticals/{code}", "{\"enabled\":false,\"sortOrder\":0,\"cities\":[],\"titleRu\":\"a\",\"titleKk\":\"a\",\"titleEn\":\"a\",\"subtitleRu\":\"a\",\"subtitleKk\":\"a\",\"subtitleEn\":\"a\",\"icon\":\"x\"}");
        b.put("POST /security/incidents", "{\"title\":\"m\",\"category\":\"OTHER\",\"severity\":\"P3\",\"reason\":\"matrix check\"}");
        b.put("PUT /security/incidents/{id}/assignment", "{\"reason\":\"matrix check\",\"version\":1}");
        b.put("PUT /security/incidents/{id}/severity", "{\"severity\":\"P2\",\"reason\":\"matrix check\",\"version\":1}");
        b.put("POST /security/incidents/{id}/status", "{\"status\":\"TRIAGED\",\"reason\":\"matrix check\",\"version\":1}");
        b.put("POST /security/fraud-cases/{id}/decision", "{\"decision\":\"CONFIRMED\",\"reason\":\"matrix check\"}");
        b.put("POST /security/policies/{key}/versions", "{\"basedOn\":0,\"title\":\"m\",\"body\":\"m\",\"reason\":\"matrix check\"}");
        b.put("POST /security/policies/{key}/versions/{version}/decision", "{\"decision\":\"REJECTED\",\"reason\":\"matrix check\"}");
        b.put("PUT /security/rules/{key}", "{\"mode\":\"MONITOR_ONLY\",\"threshold\":5,\"windowMinutes\":60,\"reason\":\"matrix check\",\"version\":1}");
        return b;
    }

    private static Map<String, Set<String>> declared() {
        Map<String, Set<String>> out = new LinkedHashMap<>();
        for (String[] group : MATRIX) {
            for (String op : group[1].strip().split("\n")) {
                assertThat(out.put(op.strip(), Set.of(group[0].split("\\+")))).as("duplicate row " + op).isNull();
            }
        }
        return out;
    }

    @Test void everyControlOperationIsInTheMatrix() {
        Set<String> mapped = new TreeSet<>();
        mapping.getHandlerMethods().forEach((info, handler) -> {
            if (info.getPathPatternsCondition() == null) return;
            for (String path : info.getPathPatternsCondition().getPatternValues()) {
                if (!path.startsWith(PREFIX + "/")) continue;
                info.getMethodsCondition().getMethods().forEach(m -> mapped.add(m.name() + " " + path.substring(PREFIX.length())));
            }
        });
        mapped.remove("GET /me"); // reports the caller's own permissions, so it must answer every operator
        assertThat(mapped).containsExactlyInAnyOrderElementsOf(declared().keySet());
    }

    @Test void eachOperationIsRefusedWithoutItsPermissionAndOpenWithIt() throws Exception {
        Map<String, RequestPostProcessor> operators = new LinkedHashMap<>();
        Map<String, Set<String>> held = new LinkedHashMap<>();
        for (OperatorRole role : OperatorRole.values()) {
            operators.put(role.code(), operator(role.code(), true));
            held.put(role.code(), role.permissions().stream().map(OperatorPermission::name).collect(Collectors.toSet()));
        }
        operators.put("no assignment", signedIn("no-row-" + BookingApiTest.uid()));
        held.put("no assignment", Set.of());
        operators.put("deactivated super_admin", operator(OperatorRole.SUPER_ADMIN.code(), false));
        held.put("deactivated super_admin", Set.of());

        List<String> wrong = new ArrayList<>();
        for (var op : declared().entrySet()) {
            for (var who : operators.entrySet()) {
                boolean allowed = op.getValue().stream().anyMatch(held.get(who.getKey())::contains);
                int status = status(op.getKey(), who.getValue());
                boolean ok = allowed ? status != 401 && status != 403 && status != 500 : status == 403;
                if (!ok) wrong.add(op.getKey() + " as " + who.getKey() + " -> " + status);
            }
        }
        assertThat(wrong).isEmpty();
    }

    private RequestPostProcessor operator(String role, boolean active) {
        String subject = role + "-" + BookingApiTest.uid();
        jdbc.sql("""
                INSERT INTO control_operator (subject, display_name, role, active, invited_by, deactivated_at)
                VALUES (:s, 'Matrix', :r, :a, 'seed', CASE WHEN :a THEN NULL ELSE clock_timestamp() END)
                """).param("s", subject).param("r", role).param("a", active).update();
        return signedIn(subject);
    }

    /** A Control sign-in token; commission rules additionally require the finance_admin role claim of the service. */
    private static RequestPostProcessor signedIn(String subject) {
        return jwt().jwt(j -> j.subject(subject).audience(List.of("zangar-api", "zangar-control-api"))
                        .claim("azp", "zangar-control").claim("roles", List.of("control", "finance_admin")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private int status(String op, RequestPostProcessor who) throws Exception {
        String[] parts = op.split(" ");
        String path = PREFIX + parts[1].replace("/notifications/{id}", "/notifications/1").replace("{slug}", "nowhere").replace("{code}", "nothing").replace("{key}", "nothing")
                .replace("{action}", "pause").replace("{version}", "1").replaceAll("\\{[A-Za-z]+}", ID);
        var r = request(HttpMethod.valueOf(parts[0]), path + QUERIES.getOrDefault(op, "")).with(who)
                .header("Idempotency-Key", UUID.randomUUID().toString());
        if (BODIES.containsKey(op)) r.contentType("application/json").content(BODIES.get(op));
        return mvc.perform(r).andReturn().getResponse().getStatus();
    }
}
