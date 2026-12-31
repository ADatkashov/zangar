package com.zangar.aitower.monitoring.application;

import com.zangar.aitower.collaboration.application.CollaborationService;
import com.zangar.aitower.config.TowerProperties;
import com.zangar.aitower.governance.application.GovernanceService;
import com.zangar.aitower.monitoring.domain.Observation;
import com.zangar.aitower.monitoring.infrastructure.ObservationRepository;
import com.zangar.aitower.registry.application.RegistryService;
import com.zangar.aitower.registry.domain.AgentState;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.shared.Audit;
import com.zangar.aitower.task.application.TaskService;
import com.zangar.aitower.web.ApiException;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class MonitoringService {
    /** {@code mainCi} is UNKNOWN without a source and STALE when the source stopped reporting. */
    public record Overview(int registeredAgents, Map<AgentState.Link, Long> agentsByLink, Map<String, Long> tasksByStatus,
                           long openDecisions, long pendingApprovals, Object openPullRequests, String mainCi,
                           BigDecimal reportedRunCostUsd, String costNote, boolean emergencyStop, Instant at) {}

    private final ObservationRepository observations;
    private final RegistryService registry;
    private final TaskService tasks;
    private final CollaborationService collaboration;
    private final GovernanceService governance;
    private final TowerProperties properties;
    private final Audit audit;
    private final Clock clock;

    MonitoringService(ObservationRepository observations, RegistryService registry, TaskService tasks,
                      CollaborationService collaboration, GovernanceService governance, TowerProperties properties,
                      Audit audit, Clock clock) {
        this.observations = observations;
        this.registry = registry;
        this.tasks = tasks;
        this.collaboration = collaboration;
        this.governance = governance;
        this.properties = properties;
        this.audit = audit;
        this.clock = clock;
    }

    @Transactional
    public void report(String source, String kind, List<Observation> items) {
        if (items.size() > 500 || source == null || source.isBlank() || kind == null || kind.isBlank()) {
            throw ApiException.badRequest("invalid_report", "Source, kind and at most 500 items");
        }
        observations.replace(source, kind, items, clock.instant());
        audit.record(Caller.OWNER, "observation.report", source, kind + " n=" + items.size());
    }

    public List<Observation> observations() {
        return observations.list();
    }

    public Overview overview() {
        var all = observations.list();
        Instant freshAfter = clock.instant().minus(properties.observationStaleAfter());
        var agents = registry.views();
        var links = agents.stream().collect(Collectors.groupingBy(a -> a.state().link(), Collectors.counting()));
        var ci = all.stream().filter(o -> "main_ci".equals(o.kind())).findFirst();
        String mainCi = ci.map(o -> o.observedAt().isAfter(freshAfter) ? o.state() : "STALE").orElse("UNKNOWN");
        var pulls = all.stream().filter(o -> "pull_request".equals(o.kind())).toList();
        Object openPulls = pulls.isEmpty() ? "UNKNOWN"
                : pulls.getFirst().observedAt().isAfter(freshAfter) ? pulls.size() : "STALE";
        return new Overview(agents.size(), links, tasks.countByStatus(), collaboration.openDecisions(), governance.pending(),
                openPulls, mainCi, tasks.reportedCost(),
                "Runtime estimate under an existing subscription; not a confirmed charge. New spending limit: 0.",
                governance.emergencyStop(), clock.instant());
    }
}
