package com.zangar.homeservices.onboarding.application;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public final class OnboardingModels {
    private OnboardingModels() {}

    public record Representative(
            @NotBlank @Size(max = 80) String firstName,
            @NotBlank @Size(max = 80) String lastName,
            @Size(max = 80) String patronymic,
            @Email @Size(max = 254) String email,
            @Size(max = 120) String position,
            @NotBlank @Size(max = 100) String policyVersion) {}

    public record Company(
            @NotBlank @Pattern(regexp = "LLP|SOLE_TRADER") String legalForm,
            @NotBlank @Pattern(regexp = "[0-9]{12}") String registrationNumber,
            @NotBlank @Size(max = 120) String officialName,
            @NotBlank @Size(max = 64) String sector) {}

    public record Profile(
            @NotBlank @Size(max = 120) String tradeName,
            @NotBlank @Size(max = 300) String description,
            @NotBlank @Size(max = 40) String city,
            @NotBlank @Size(max = 240) String address,
            @NotBlank @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
            @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String whatsapp) {}

    public record Application(
            UUID id, String status, Representative representative, Company company, Profile profile,
            boolean hasLogo, @JsonFormat(shape = JsonFormat.Shape.STRING) OffsetDateTime submittedAt, UUID submissionId, String rejectionReason, List<String> corrections, String correctionStage,
            UUID partnerId) {}

    public record Policy(String version, String termsUrl, String privacyUrl, boolean testOnly) {}
    public record Option(String slug, String nameRu, String nameKk, String nameEn) {}
    public record Setup(List<Option> sectors, List<Option> cities, Policy policy) {}
    public record Event(String status, @JsonFormat(shape = JsonFormat.Shape.STRING) OffsetDateTime occurredAt, String actorSubject, String reason, String corrections, String correctionStage) {}

    public record Decision(
            @NotBlank @Pattern(regexp = "START|APPROVE|REJECT") String action,
            Boolean authorityVerified,
            @Size(max = 500) String reason,
            @Size(max = 10) List<@NotBlank @Size(max = 240) String> corrections,
            @Pattern(regexp = "representative|company|profile") String correctionStage,
            @jakarta.validation.constraints.NotNull UUID submissionId) {}
}
