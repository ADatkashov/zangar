package com.zangar.homeservices.marketing.ai.domain;

import com.zangar.homeservices.marketing.domain.AgentPrincipals;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * The fixed registry of marketing agents: who they are, what each may be asked to do, how far it may go and which of its outputs a
 * human must approve. It is code, not configuration: no request, setting or model answer can widen it. Every action is advice or a
 * draft; the construction of a profile fails for anything that would change, spend, publish, send, export or approve.
 */
public final class AgentCatalog {
    private AgentCatalog() {}

    /** Actor name of an agent wherever a principal is stored or checked. */
    public static final String PRINCIPAL_PREFIX = AgentPrincipals.PREFIX;

    /** Highest autonomy any agent can have: drafts. Changes and spending need levels 3 and 4, which no agent reaches. */
    public static final int MAX_AGENT_AUTONOMY = 2;

    /** Actions no agent may ever hold, whatever the owner's AI settings say. */
    public static final Set<String> FORBIDDEN_ACTIONS = Set.of("spend_money", "launch_paid_ads", "publish_externally",
            "send_mass_message", "export_personal_data", "raise_budget", "approve_request");

    private static final Pattern CODE = Pattern.compile("[a-z][a-z_]{2,39}");

    /** {@code requiresApproval}: a human must approve the output before anyone uses it. Nothing executes it automatically. */
    public record Action(String code, AutonomyPolicy.Kind kind, boolean requiresApproval) {
        public Action {
            if (!CODE.matcher(code).matches()) throw new IllegalArgumentException("Bad action code: " + code);
            if (FORBIDDEN_ACTIONS.contains(code)) throw new IllegalArgumentException("Forbidden agent action: " + code);
            if (kind != AutonomyPolicy.Kind.ADVICE && kind != AutonomyPolicy.Kind.DRAFT) {
                throw new IllegalArgumentException("Agents only advise and draft: " + code);
            }
        }
    }

    public record Agent(String id, String name, String role, int maxAutonomy, List<Action> actions) {
        public Agent {
            if (!CODE.matcher(id).matches()) throw new IllegalArgumentException("Bad agent id: " + id);
            if (maxAutonomy < 1 || maxAutonomy > MAX_AGENT_AUTONOMY) throw new IllegalArgumentException("Bad autonomy: " + id);
            actions = List.copyOf(actions);
            if (actions.isEmpty()) throw new IllegalArgumentException("No actions: " + id);
        }

        public Optional<Action> action(String code) {
            return actions.stream().filter(a -> a.code().equals(code)).findFirst();
        }

        public String principal() {
            return PRINCIPAL_PREFIX + id;
        }
    }

    private static final List<Agent> AGENTS = List.of(
            new Agent("director", "Director", "Coordinates marketing work: proposes priorities and a weekly plan for humans to decide.",
                    2, List.of(advice("prioritise_work"), approvedDraft("weekly_plan_draft"))),
            new Agent("research", "Research", "Structures research questions and summarises the facts it is given; never invents market data.",
                    1, List.of(advice("research_brief"))),
            new Agent("growth", "Growth", "Proposes growth hypotheses and experiments with a measurable success criterion.",
                    2, List.of(advice("growth_ideas"), approvedDraft("experiment_proposal"))),
            new Agent("content", "Content", "Plans content themes and a calendar.",
                    2, List.of(approvedDraft("content_calendar_draft"))),
            new Agent("copywriter", "Copywriter", "Writes RU, KK and EN copy drafts without invented discounts, prices or guarantees.",
                    2, List.of(approvedDraft("copy_draft"))),
            new Agent("designer", "Designer", "Describes visuals as a text brief; it produces no images.",
                    2, List.of(approvedDraft("design_brief"))),
            new Agent("video", "Video", "Describes videos as a text script and shot brief; it produces no video.",
                    2, List.of(approvedDraft("video_brief"))),
            new Agent("performance", "Performance", "Reviews supplied campaign figures and suggests changes; it cannot change campaigns or budgets.",
                    2, List.of(advice("performance_review"), approvedDraft("budget_reallocation_proposal"))),
            new Agent("partner", "Partner", "Prepares partner acquisition notes and outreach drafts; it contacts nobody.",
                    2, List.of(approvedDraft("partner_outreach_draft"))),
            new Agent("crm", "CRM", "Drafts lifecycle messages and segment ideas from aggregates; it sends nothing and sees no personal data.",
                    2, List.of(approvedDraft("lifecycle_message_draft"), approvedDraft("segment_proposal"))),
            new Agent("seo_aso", "SEO/ASO", "Drafts keywords and store listing texts.",
                    2, List.of(advice("keyword_brief"), approvedDraft("store_listing_draft"))),
            new Agent("analyst", "Analyst", "Explains supplied metrics and says when data is insufficient.",
                    1, List.of(advice("metrics_summary"))),
            new Agent("compliance", "Compliance", "Points out legal, consent and brand risks in a draft. Its review is advice, never an approval.",
                    1, List.of(advice("compliance_review"))));

    public static List<Agent> agents() {
        return AGENTS;
    }

    public static Optional<Agent> find(String id) {
        return AGENTS.stream().filter(a -> a.id().equals(id)).findFirst();
    }

    private static Action advice(String code) {
        return new Action(code, AutonomyPolicy.Kind.ADVICE, false);
    }

    private static Action approvedDraft(String code) {
        return new Action(code, AutonomyPolicy.Kind.DRAFT, true);
    }
}
