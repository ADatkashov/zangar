package com.zangar.homeservices.marketing.ai.domain;

import com.zangar.homeservices.marketing.ai.application.PromptRegistry;
import com.zangar.homeservices.marketing.ai.application.ToolRegistry;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** The agent registry cannot express, and no agent holds, an action that spends, launches, publishes, sends, exports or approves. */
class AgentCatalogTest {
    @Test void theThirteenAgentsAreRegisteredOnceEachWithARoleAndAPrompt() {
        assertThat(AgentCatalog.agents()).extracting(AgentCatalog.Agent::id).containsExactly("director", "research", "growth", "content",
                "copywriter", "designer", "video", "performance", "partner", "crm", "seo_aso", "analyst", "compliance");
        for (AgentCatalog.Agent a : AgentCatalog.agents()) {
            assertThat(a.role()).isNotBlank();
            assertThat(PromptRegistry.forAgent(a.id()).system()).contains(a.role());
        }
    }

    @Test void noAgentHoldsAForbiddenActionThroughTheCatalogOrTheToolRegistry() {
        ToolRegistry tools = ToolRegistry.agentTools();
        assertThat(tools.names()).doesNotContainAnyElementsOf(AgentCatalog.FORBIDDEN_ACTIONS);
        for (AgentCatalog.Agent a : AgentCatalog.agents()) {
            for (String forbidden : AgentCatalog.FORBIDDEN_ACTIONS) {
                assertThat(a.action(forbidden)).isEmpty();
                assertThatThrownBy(() -> tools.authorize(forbidden, a.id(), Map.of("brief", "x")))
                        .isInstanceOf(ToolRegistry.ToolRejection.class).hasMessage("unknown_tool");
            }
        }
    }

    @Test void aForbiddenOrChangingActionCannotEvenBeDeclared() {
        for (String forbidden : AgentCatalog.FORBIDDEN_ACTIONS) {
            assertThatThrownBy(() -> new AgentCatalog.Action(forbidden, AutonomyPolicy.Kind.DRAFT, true))
                    .isInstanceOf(IllegalArgumentException.class);
        }
        for (var kind : List.of(AutonomyPolicy.Kind.INTERNAL_CHANGE, AutonomyPolicy.Kind.EXTERNAL_SPEND)) {
            assertThatThrownBy(() -> new AgentCatalog.Action("some_change", kind, true)).isInstanceOf(IllegalArgumentException.class);
        }
        assertThatThrownBy(() -> new AgentCatalog.Agent("greedy", "Greedy", "r", 3,
                List.of(new AgentCatalog.Action("idea_draft", AutonomyPolicy.Kind.DRAFT, true))))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test void evenAtOwnerLevelFourAnAgentsCapDeniesEveryChangeAndSpend() {
        for (AgentCatalog.Agent a : AgentCatalog.agents()) {
            var limits = new AutonomyPolicy.Limits(a.maxAutonomy(), false, true, true, 1_000_000, 1_000_000, 1_000_000, 100,
                    Set.of("x"), Instant.now().plusSeconds(60));
            for (var kind : List.of(AutonomyPolicy.Kind.INTERNAL_CHANGE, AutonomyPolicy.Kind.EXTERNAL_SPEND)) {
                assertThat(AutonomyPolicy.decide(limits, new AutonomyPolicy.Action("x", kind, 1, 1, 0, 0), Instant.now()).verdict())
                        .isEqualTo(AutonomyPolicy.Verdict.DENY);
            }
        }
    }

    @Test void anAgentCanOnlyUseItsOwnAllowList() {
        ToolRegistry tools = ToolRegistry.agentTools();
        assertThat(tools.authorize("copy_draft", "copywriter", Map.of("brief", "x")).kind()).isEqualTo(AutonomyPolicy.Kind.DRAFT);
        assertThatThrownBy(() -> tools.authorize("copy_draft", "analyst", Map.of("brief", "x"))).hasMessage("role_not_allowed");
    }

    @Test void designerAndVideoAnswerWithALabelledTextBriefOnly() throws Exception {
        for (String agent : List.of("designer", "video")) {
            var reply = new com.zangar.homeservices.marketing.ai.infrastructure.MockAiProvider().complete(new AiProvider.Request(
                    "agent_task", "agent_" + agent, 1, "mock-1", "s", "u", 100, java.time.Duration.ofSeconds(1)));
            assertThat(reply.mock()).isTrue();
            assertThat(reply.text()).startsWith("[MOCK]").doesNotContain("http");
        }
    }
}
