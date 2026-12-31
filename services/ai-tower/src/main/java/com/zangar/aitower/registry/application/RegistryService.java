package com.zangar.aitower.registry.application;

import com.zangar.aitower.config.TowerProperties;
import com.zangar.aitower.registry.domain.Agent;
import com.zangar.aitower.registry.domain.AgentState;
import com.zangar.aitower.registry.infrastructure.RegistryRepository;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.security.Tokens;
import com.zangar.aitower.shared.Audit;
import com.zangar.aitower.web.ApiException;
import java.io.IOException;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

@Service
public class RegistryService {
    public record AgentView(Agent agent, AgentState state) {}

    /** The token is returned once and never stored. */
    public record IssuedRunner(String name, String token, List<String> agentIds) {}

    private final RegistryRepository repository;
    private final TowerProperties properties;
    private final Audit audit;
    private final Clock clock;

    RegistryService(RegistryRepository repository, TowerProperties properties, Audit audit, Clock clock) {
        this.repository = repository;
        this.properties = properties;
        this.audit = audit;
        this.clock = clock;
    }

    public Agent require(String id) {
        return repository.agent(id).orElseThrow(() -> ApiException.notFound("Agent"));
    }

    public AgentView view(String id) {
        return view(require(id));
    }

    public List<AgentView> views() {
        return repository.agents().stream().map(this::view).toList();
    }

    private AgentView view(Agent agent) {
        Instant now = clock.instant();
        return new AgentView(agent, AgentState.of(agent, repository.facts(agent.id()),
                now.minus(properties.runnerStaleAfter()), now.minus(properties.observationStaleAfter())));
    }

    @Transactional
    public void setPaused(String agentId, boolean paused) {
        require(agentId);
        repository.setPaused(agentId, paused);
        audit.record(Caller.OWNER, paused ? "agent.pause" : "agent.resume", agentId, "");
    }

    @Transactional
    public IssuedRunner issueRunner(String name, List<String> agentIds) {
        agentIds.forEach(this::require);
        if (repository.runnerExists(name)) {
            throw ApiException.conflict("runner_exists", "Runner names are not reused");
        }
        String token = Tokens.generate();
        repository.addRunner(name, Tokens.hash(token), agentIds, clock.instant());
        agentIds.forEach(id -> repository.setRuntime(id, "CLAUDE_CODE"));
        audit.record(Caller.OWNER, "runner.issue", name, String.join(",", agentIds));
        return new IssuedRunner(name, token, agentIds);
    }

    @Transactional
    public void revokeRunner(String name) {
        if (repository.revokeRunner(name, clock.instant()) == 0) {
            throw ApiException.notFound("Runner");
        }
        audit.record(Caller.OWNER, "runner.revoke", name, "");
    }

    public void heartbeat(Caller runner, String runtimes) {
        repository.runnerSeen(runner.id(), runtimes, clock.instant());
    }

    /** Loads the organisation on start. Idempotent. */
    @Service
    @ConditionalOnWebApplication
    static class Seed implements ApplicationRunner {
        private final RegistryRepository repository;
        private final ObjectMapper mapper;

        Seed(RegistryRepository repository, ObjectMapper mapper) {
            this.repository = repository;
            this.mapper = mapper;
        }

        @Override
        @Transactional
        public void run(ApplicationArguments args) throws IOException {
            try (var in = new ClassPathResource("organization.json").getInputStream()) {
                for (var node : mapper.readTree(in)) {
                    var values = (tools.jackson.databind.node.ObjectNode) node;
                    values.put("paused", false);
                    values.put("instructionsVersion", 1);
                    repository.seed(mapper.treeToValue(values, Agent.class));
                }
            }
        }
    }
}
