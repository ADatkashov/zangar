package com.zangar.homeservices.operators.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import com.zangar.homeservices.web.ConfigurationLogRepository;
import java.util.List;
import tools.jackson.databind.JsonNode;

/** Wire types of the administrators section and the audit log. No personal data beyond the operator's display name. */
public final class AdminDtos {
    private AdminDtos() {}

    public record OperatorView(String subject, String displayName, String role, boolean active, String invitedBy,
                               String createdAt, String updatedAt, String deactivatedAt) {}

    /** bootstrapSubjects: deployment-configured super admins that exist without a row (honest: they are not editable here). */
    public record OperatorPage(long total, List<OperatorView> items, List<String> bootstrapSubjects) {}

    public record InviteOperator(@NotBlank @Size(max = 128) String subject, @NotBlank @Size(max = 80) String displayName,
                                 @NotBlank @Size(max = 20) String role) {}

    public record ChangeRole(@NotBlank @Size(max = 20) String role, @Size(max = 500) String reason) {}

    public record Reason(@Size(max = 500) String reason) {}

    public record AuditEntryView(long id, String actorSubject, String actorRole, String action, String targetType,
                                 String targetId, JsonNode before, JsonNode after, String reason, String createdAt) {}

    public record AuditPage(long total, List<AuditEntryView> items) {}

    public record ConfigurationPage(long total, List<ConfigurationLogRepository.Entry> items) {}
}
