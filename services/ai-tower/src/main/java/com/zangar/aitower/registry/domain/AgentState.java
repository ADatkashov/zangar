package com.zangar.aitower.registry.domain;

import java.time.Instant;

/**
 * What can honestly be said about an agent now. {@code link} separates managed, observed and unconnected agents;
 * a commit or an open pull request never makes an agent RUNNING.
 */
public record AgentState(Link link, Status status, String source, Instant at) {
    public enum Link { MANAGED, CONNECTED_UNPROVEN, OBSERVED, MANUAL_HANDOFF, NOT_CONNECTED, DEMO }

    public enum Status { RUNNING, IDLE, PAUSED, OFFLINE, UNCONNECTED, UNKNOWN, STALE }

    /**
     * @param liveLeaseAt   heartbeat of a run holding a live lease, or null
     * @param runnerSeenAt  last heartbeat of a runner allowed to act for the agent, or null
     * @param confirmedRuns runs this agent's runtime has acknowledged
     * @param observedAt    newest outside observation, or null
     */
    public record Facts(Instant liveLeaseAt, Instant runnerSeenAt, long confirmedRuns, String observedSource,
                        Instant observedAt) {}

    public static AgentState of(Agent agent, Facts facts, Instant runnerFreshAfter, Instant observationFreshAfter) {
        if ("DEMO".equals(agent.runtime())) {
            return new AgentState(Link.DEMO, Status.UNKNOWN, "demo", null);
        }
        if (facts.runnerSeenAt() != null) {
            boolean fresh = facts.runnerSeenAt().isAfter(runnerFreshAfter);
            Link link = facts.confirmedRuns() > 0 ? Link.MANAGED : Link.CONNECTED_UNPROVEN;
            Status status = !fresh ? Status.OFFLINE
                    : facts.liveLeaseAt() != null ? Status.RUNNING
                    : agent.paused() ? Status.PAUSED : Status.IDLE;
            return new AgentState(link, status, "runner heartbeat",
                    facts.liveLeaseAt() != null ? facts.liveLeaseAt() : facts.runnerSeenAt());
        }
        if (facts.observedAt() != null) {
            Status status = facts.observedAt().isAfter(observationFreshAfter) ? Status.UNKNOWN : Status.STALE;
            return new AgentState("CLOUD_SESSION".equals(agent.runtime()) ? Link.MANUAL_HANDOFF : Link.OBSERVED,
                    agent.paused() ? Status.PAUSED : status, facts.observedSource(), facts.observedAt());
        }
        return new AgentState("CLOUD_SESSION".equals(agent.runtime()) ? Link.MANUAL_HANDOFF : Link.NOT_CONNECTED,
                agent.paused() ? Status.PAUSED : Status.UNCONNECTED, "registry", null);
    }
}
