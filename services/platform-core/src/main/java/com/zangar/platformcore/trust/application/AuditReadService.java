package com.zangar.platformcore.trust.application;

import com.zangar.platformcore.trust.infrastructure.AuditRepository;
import com.zangar.platformcore.web.ApiException;
import java.util.List;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** Reads for Control. A caller needs the {@code control} role and to be a listed security reader. */
@Service
@ConditionalOnProperty(name = "zangar.core.trust.enabled", havingValue = "true")
public class AuditReadService {
    private static final int MAX_LIMIT = 100;

    private final AuditRepository audit;
    private final SecurityReaders readers;

    AuditReadService(AuditRepository audit, SecurityReaders readers) {
        this.audit = audit;
        this.readers = readers;
    }

    public record Caller(String subject, List<String> roles) { }

    /** {@code next} is the {@code beforeId} of the following page, null on the last one. */
    public record Page(List<AuditRecord> items, Long next) { }

    public record Summary(List<AuditRepository.Total> totals) { }

    public Page events(Caller caller, AuditQuery query, int limit) {
        authorize(caller);
        if (limit < 1 || limit > MAX_LIMIT) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        List<AuditRecord> found = audit.find(query, limit + 1);
        if (found.size() <= limit) {
            return new Page(found, null);
        }
        List<AuditRecord> items = found.subList(0, limit);
        return new Page(List.copyOf(items), items.getLast().id());
    }

    public Summary summary(Caller caller, AuditQuery query) {
        authorize(caller);
        return new Summary(audit.totals(query));
    }

    private void authorize(Caller caller) {
        if (caller.roles() == null || !caller.roles().contains("control") || !readers.allows(caller.subject())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied");
        }
    }
}
