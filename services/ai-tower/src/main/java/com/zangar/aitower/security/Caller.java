package com.zangar.aitower.security;

import java.util.List;
import java.util.UUID;

/** The authenticated principal. A runner may act only for the agents its token was issued for. */
public record Caller(boolean owner, UUID id, String name, List<String> agentIds) {
    public static final String OWNER = "OWNER";

    public static Caller ownerCaller() {
        return new Caller(true, null, OWNER, List.of());
    }

    public boolean mayActAs(String agentId) {
        return owner || agentIds.contains(agentId);
    }
}
