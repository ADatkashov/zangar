package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.operators.application.AdminDtos.AuditPage;
import com.zangar.homeservices.operators.infrastructure.AuditLogRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** Read side of the append-only audit log, with the validation of its filters. */
@Service
public class AuditLogService {
    private final AuditLogRepository log;

    AuditLogService(AuditLogRepository log) {
        this.log = log;
    }

    public AuditPage page(String actor, String action, String targetType, String targetId, String from, String to, int limit, int offset) {
        if (limit < 1 || limit > 100 || offset < 0 || (targetType != null && !targetType.matches("operator|client|order|incident|fraud_case|risk_rule"))
                || (action != null && !action.matches("[a-z]+\\.[a-z_]+")) || size(actor) || size(targetId)) {
            throw invalid();
        }
        OffsetDateTime fromAt = instant(from), toAt = instant(to);
        var filter = new AuditLogRepository.Filter(actor, action, targetType, targetId, fromAt, toAt);
        long total = log.count(filter);
        return new AuditPage(total, log.page(filter, limit, offset));
    }

    private static boolean size(String v) { return v != null && v.length() > 128; }

    private static OffsetDateTime instant(String v) {
        if (v == null || v.isBlank()) return null;
        try {
            return Instant.parse(v).atOffset(ZoneOffset.UTC);
        } catch (DateTimeParseException e) {
            throw invalid();
        }
    }

    private static ApiException invalid() {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_audit_query",
                "limit 1-100, offset >= 0, known filters and ISO-8601 instants (from, to) are required");
    }
}
