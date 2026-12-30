package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import com.zangar.homeservices.marketing.ai.domain.AutonomyPolicy;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Allow-list of business tools an AI proposal may call. There is no generic SQL or command tool. A call is accepted only for a
 * registered tool, a permitted role and parameters that match the declared names and types; anything else is refused.
 */
public final class ToolRegistry {
    public enum Type { STRING, TEXT, INTEGER, UUID, BOOLEAN }

    public record Param(String name, Type type, boolean required) {}

    public record Tool(String name, Set<String> roles, AutonomyPolicy.Kind kind, List<Param> params) {}

    public static final class ToolRejection extends RuntimeException {
        public ToolRejection(String message) {
            super(message);
        }
    }

    private final Map<String, Tool> tools;

    public ToolRegistry(List<Tool> tools) {
        this.tools = tools.stream().collect(java.util.stream.Collectors.toUnmodifiableMap(Tool::name, t -> t));
    }

    /** The tools of stage 1. All are read, advice or draft kinds; none spends money or contacts an external system. */
    public static ToolRegistry stageOne() {
        Set<String> control = Set.of("control");
        return new ToolRegistry(List.of(
                new Tool("get_marketing_overview", control, AutonomyPolicy.Kind.READ, List.of()),
                new Tool("create_campaign_draft", control, AutonomyPolicy.Kind.DRAFT, List.of(
                        new Param("name", Type.STRING, true), new Param("objective", Type.STRING, true),
                        new Param("channel", Type.STRING, true), new Param("budgetTotalTenge", Type.INTEGER, false)))));
    }

    /** The agents' allow-lists as tools: the tool is the action, its roles are the agents of {@link AgentCatalog} that hold it. */
    public static ToolRegistry agentTools() {
        Map<String, Set<String>> agents = new HashMap<>();
        Map<String, AutonomyPolicy.Kind> kinds = new HashMap<>();
        for (AgentCatalog.Agent agent : AgentCatalog.agents()) {
            for (AgentCatalog.Action action : agent.actions()) {
                agents.computeIfAbsent(action.code(), k -> new HashSet<>()).add(agent.id());
                kinds.put(action.code(), action.kind());
            }
        }
        return new ToolRegistry(kinds.entrySet().stream().map(e -> new Tool(e.getKey(), Set.copyOf(agents.get(e.getKey())), e.getValue(),
                List.of(new Param("brief", Type.TEXT, true)))).toList());
    }

    public Tool authorize(String name, String role, Map<String, Object> args) {
        Tool t = tools.get(name);
        if (t == null) throw new ToolRejection("unknown_tool");
        if (!t.roles().contains(role)) throw new ToolRejection("role_not_allowed");
        Map<String, Object> a = args == null ? Map.of() : args;
        for (String key : a.keySet()) {
            if (t.params().stream().noneMatch(p -> p.name().equals(key))) throw new ToolRejection("unexpected_param");
        }
        for (Param p : t.params()) {
            Object v = a.get(p.name());
            if (v == null) {
                if (p.required()) throw new ToolRejection("missing_param");
                continue;
            }
            boolean ok = switch (p.type()) {
                case STRING -> v instanceof String s && s.length() <= 500;
                case TEXT -> v instanceof String s && s.length() <= 2000;
                case INTEGER -> v instanceof Integer || v instanceof Long;
                case BOOLEAN -> v instanceof Boolean;
                case UUID -> v instanceof String s && s.matches("[0-9a-fA-F-]{36}");
            };
            if (!ok) throw new ToolRejection("bad_param_type");
        }
        return t;
    }

    public Set<String> names() {
        return tools.keySet();
    }
}
