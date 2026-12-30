package com.zangar.homeservices.marketing.ai.infrastructure;

import com.zangar.homeservices.marketing.ai.application.AiGateway;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.marketing.ai.domain.AiTowerPort;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * DEV adapter of the AI Tower: runs a task synchronously through the shared gateway, which holds only the offline mock provider.
 * Results live in the memory of this instance (the newest {@value #CAPACITY}); they are lost on restart and not shared between
 * instances. Run and usage records are stored by the caller.
 */
@Component
public class DevAiTowerAdapter implements AiTowerPort {
    static final int CAPACITY = 500;
    private static final Duration CALL_TIMEOUT = Duration.ofSeconds(20);

    private final AiGateway gateway;
    private final Map<UUID, Result> results = new LinkedHashMap<>() {
        @Override
        protected boolean removeEldestEntry(Map.Entry<UUID, Result> eldest) {
            return size() > CAPACITY;
        }
    };

    DevAiTowerAdapter(AiGateway gateway) {
        this.gateway = gateway;
    }

    @Override
    public void submit(Task t) {
        Result result;
        try {
            var out = gateway.call(new AiProvider.Request("agent_task", t.promptId(), t.promptVersion(), "mock-1", t.system(), t.user(),
                    800, CALL_TIMEOUT));
            result = new Result(t, out.result(), null);
        } catch (AiGateway.AiUnavailableException e) {
            result = new Result(t, null, "provider_unavailable");
        }
        synchronized (results) {
            results.put(t.id(), result);
        }
    }

    @Override
    public Optional<Result> result(UUID taskId) {
        synchronized (results) {
            return Optional.ofNullable(results.get(taskId));
        }
    }
}
