package com.zangar.homeservices.settings.application;

import com.zangar.homeservices.settings.infrastructure.IntegrityCheckRepository;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read-only data and service health checks for Control (slot 117 "Проверка целостности"). Never modifies data. */
@Service
public class IntegrityCheckService {
    public record Check(String key, String status, long count) {}

    public record Result(String checkedAt, String status, List<Check> checks) {}

    private final IntegrityCheckRepository repository;

    IntegrityCheckService(IntegrityCheckRepository repository) {
        this.repository = repository;
    }

    /** Audited run: the audit event and the checks share one transaction. */
    @Transactional
    public Result run(Jwt actor) {
        repository.audit(actor);
        List<Check> checks = repository.violations().entrySet().stream()
                .map(e -> new Check(e.getKey(), e.getValue() == 0 ? "ok" : "warning", e.getValue())).toList();
        boolean ok = checks.stream().allMatch(c -> "ok".equals(c.status()));
        return new Result(OffsetDateTime.now().toString(), ok ? "ok" : "warning", checks);
    }
}
