package com.zangar.homeservices.verification.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Wire shapes of the verification center. */
public final class VerificationModels {
    private VerificationModels() {}

    /** Who a request is about, resolved from the caller's token, never from input. */
    public record Subject(String type, UUID id, String name, UUID partnerId) {}

    public record Request(UUID id, String subjectType, UUID subjectId, String subjectName, String partnerName, String type,
                          String status, int version, UUID previousId, boolean appealed, String provider, String reason,
                          Instant expiresAt, Instant submittedAt, Instant decidedAt, Instant createdAt) {}

    public record Document(UUID id, String contentType, int sizeBytes, Instant createdAt) {}

    /** [actorSubject] is filled for Control only. */
    public record HistoryEntry(String action, String reason, String actorRole, String actorSubject, Instant at) {}

    /** [specialistVerified] is the badge clients currently see; null for a company. */
    public record Detail(Request request, List<Document> documents, List<HistoryEntry> history, Boolean specialistVerified) {}

    public record NewRequest(@NotBlank String type) {}

    public record NewDocument(@NotBlank @Pattern(regexp = "image/jpeg|image/png") String contentType,
                              @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    public record DocumentUpload(UUID documentId, String uploadUrl, Instant expiresAt) {}

    public record Appeal(@NotBlank @Size(max = 500) String reason) {}

    public record Decision(@NotBlank @Pattern(regexp = "START|APPROVE|REJECT|REVOKE") String action,
                           @Size(max = 500) String reason, Instant expiresAt, @NotNull Integer version) {}
}
