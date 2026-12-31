package com.zangar.homeservices.restrictions.application;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.http.HttpStatus;

/** Restrictions and appeals. */
public final class RestrictionDtos {
    private RestrictionDtos() {}

    /** What the operator decided. {@code expiresAt} null means until lifted by a person. */
    public record Terms(String reason, String partyNote, OffsetDateTime expiresAt) {
        public Terms {
            reason = reason.strip();
            partyNote = partyNote == null || partyNote.isBlank() ? null : partyNote.strip();
            if (expiresAt != null && !expiresAt.isAfter(OffsetDateTime.now())) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_expiry", "The expiry must be in the future");
            }
        }
    }

    public record Appeal(String id, String message, String status, String createdAt, String decidedBy, String decidedAt,
                         String decisionReason) {}

    /** The operator's view. Texts are null once erased with the account; {@code reason} also for records older than this one. */
    public record Restriction(String id, String subjectType, String subjectId, String subjectName, String reason,
                              String partyNote, String source, String createdBy, String createdAt, String expiresAt,
                              String liftedAt, String liftedBy, String liftKind, String liftReason, String erasedAt, Appeal appeal) {}

    public record RestrictionPage(long total, List<Restriction> items) {}

    /** The restricted person's view: no internal reason and no operator identity. */
    public record MyRestriction(String id, String subjectType, String refuses, String partyNote, String createdAt,
                                String expiresAt, String liftedAt, String liftKind, MyAppeal appeal, boolean canAppeal) {}

    public record MyAppeal(String message, String status, String createdAt, String decidedAt, String decisionReason) {}

    public record NewAppeal(@NotBlank @Size(max = 2000) String message) {}

    public record AppealDecision(@NotBlank @Pattern(regexp = "accept|reject") String decision,
                                 @NotBlank @Size(max = 500) String reason) {}
}
