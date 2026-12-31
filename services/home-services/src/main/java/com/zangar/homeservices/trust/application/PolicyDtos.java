package com.zangar.homeservices.trust.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;

/** Wire shapes of the Control security policy API. */
public final class PolicyDtos {
    private PolicyDtos() {}

    /** {@code status} is PENDING, APPROVED or REJECTED; {@code inForce} marks the newest approved version. */
    public record PolicyVersion(String key, int version, String title, String body, String reason, Integer restoredFrom,
                                String author, String createdAt, String status, String decidedBy, String decidedAt,
                                String decisionReason, boolean inForce) {}

    public record PolicySummary(String key, int latestVersion, Integer inForceVersion, String inForceTitle,
                                Integer pendingVersion) {}

    public record PolicyDetail(String key, List<PolicyVersion> versions) {}

    /** With {@code restoredFrom} the title and text of that version are copied and the ones sent are ignored. */
    public record DraftPolicy(@NotNull Integer basedOn, @Size(max = 200) String title, @Size(max = 20000) String body,
                              @NotBlank @Size(max = 500) String reason, Integer restoredFrom) {}

    public record DecidePolicy(@NotNull String decision, @NotBlank @Size(max = 500) String reason) {}
}
