package com.zangar.homeservices.marketing.domain;

/** How an AI agent is named wherever a principal is stored or checked; no human sign-in subject starts with the prefix. */
public final class AgentPrincipals {
    private AgentPrincipals() {}

    public static final String PREFIX = "agent:";

    public static boolean isAgent(String subject) {
        return subject.startsWith(PREFIX);
    }
}
